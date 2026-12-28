{-# LANGUAGE Safe #-}

-- Covers Parun.Play.Draft, over the card pool where its bots pick.
module Parun.DraftSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Parun.Boosters as Boosters
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Legality as Legality
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.Limited as Limited
import qualified Parun.Play.Sealed as Sealed
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | A card of a set nobody prints, by its number.
marked :: String -> PrintingIdentity.PrintingIdentity
marked = PrintingIdentity.MkPrintingIdentity (Text.pack "TST") . Text.pack

-- | A draft of four-card packs marked with their round and seat: "2-7-1" is
-- a card of the pack seat 7 opens in round 2.
small :: Draft.Draft
small = Draft.new (fmap (\seat -> fmap (\r -> fmap (\card -> marked (List.intercalate "-" (fmap show [r, seat, card]))) [0 .. 3 :: Int]) [1 .. 3]) [0 .. 7])

-- | The draft before each pick, the player picking as a bot would, and once it
-- is over.
played :: Draft.Cards -> Draft.Draft -> [Draft.Draft]
played cards draft = case Maybe.listToMaybe (Draft.seats draft) >>= \you -> Draft.choice cards (Draft.pack you) (Draft.picks you) of
  Just card -> draft : played cards (Draft.picking cards card draft)
  Nothing -> [draft]

-- | How many of a deck's spells its best two colours do not cast.
splash :: Deck.Deck -> Int
splash deck =
  let cards = Foldable.concatMap (\(printing, n) -> replicate (Natural.toIntSaturating n) (Printing.card printing)) (Map.toList (Deck.cards deck))
      spells = filter (not . Foldable.null . CardColors.castableFaces CardColors.every) cards
      off pair = Foldable.length (filter (Foldable.null . CardColors.castableFaces pair) spells)
   in Foldable.minimum (fmap off Limited.pairs)

spec :: (Stack.HasCallStack, MonadIO.MonadIO n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> n ()
spec s dataRoot registry = Spec.describe s "Draft" $ do
  let sound = (either (S.brokenCorpus s) pure Monad.=<<)
      loaded path = Boosters.load path >>= either (Spec.assertFailure s . Text.unpack) pure
      -- A draft of a set at a fixed seed, and its cards.
      drafted booster = do
        coloured <- sound (Sealed.colouring registry booster)
        let packs = fmap (Sealed.opened Draft.count coloured booster (Key.UnsafeKey (Seq.replicate 8 15456))) [0 .. 7]
        cards <- sound (Draft.known registry booster (Foldable.concat (Foldable.concat packs)))
        pure (cards, packs, played cards (Draft.new packs))
      -- These commons, as rated so, by number.
      table cards = fmap Map.fromList . Traversable.for (zip [1 :: Int ..] cards) $ \(n, (rating, name)) -> do
        card <- S.cardOf s registry name
        let identity = marked (show n)
        pure (identity, (rating, (Printing.ofCard card) {Printing.identity = Just identity}))

  Spec.it s "CR 905.1b passes to the left in rounds 1 and 3, and to the right in round 2" $ do
    let every = played Map.empty small
        yours = fmap Draft.picks (Maybe.listToMaybe (Draft.seats (Foldable.foldl' (\_ x -> x) small every)))
        opened = fmap (fmap (Text.unpack . Text.dropEnd 2 . PrintingIdentity.number)) yours
    Spec.assertEqWith s "whose packs you pick from" opened (Just ["1-0", "1-7", "1-6", "1-5", "2-0", "2-1", "2-2", "2-3", "3-0", "3-7", "3-6", "3-5"])
    Spec.assertEqWith s "rounds" (fmap Draft.roundNumber (take 12 every)) (Foldable.concatMap (replicate 4) [1, 2, 3])
    Spec.assertEqWith s "directions" (fmap Draft.direction (take 12 every)) (Foldable.concatMap (replicate 4) [Draft.MkLeft, Draft.MkRight, Draft.MkLeft])
    Spec.assertEqWith s "over" (fmap Draft.over every) (replicate 12 False <> [True])

  Spec.it s "picks only a card of the pack in front of you, and one copy of it" $ do
    let twice = Draft.new (replicate 8 [[marked "1", marked "1"]])
    Spec.assertEqWith s "another's" (Draft.picking Map.empty (marked "1-3-0") small) small
    Spec.assertEqWith s "one copy" (fmap (Foldable.length . Draft.pack) (Draft.seats (Draft.picking Map.empty (marked "1") twice))) (replicate 8 1)

  Spec.it s "CR 905.1c a bot picks by its pack and its own picks alone" $ do
    path <- Boosters.listRoot (Boosters.rootIn dataRoot) >>= maybe (Spec.assertFailure s "no such set") pure . Map.lookup (Text.pack "FDN")
    (cards, _, states) <- loaded path >>= drafted
    let mid = Maybe.listToMaybe (drop 20 states)
        bot = 3 :: Int
        others change draft = Draft.MkDraft (zipWith (\i seat -> if i == bot then seat {Draft.unopened = []} else change seat) [0 ..] (Draft.seats draft))
        -- Every other seat's cards turned about, the first of each pack still
        -- there to pick.
        changed = others (\seat -> seat {Draft.pack = take 1 (Draft.pack seat) <> reverse (Draft.picks seat), Draft.picks = drop 1 (Draft.pack seat), Draft.unopened = []})
        pickOf draft = do
          mine <- Maybe.listToMaybe (Draft.seats draft) >>= Maybe.listToMaybe . Draft.pack
          seat <- Maybe.listToMaybe (drop bot (Draft.seats (Draft.picking cards mine draft)))
          Maybe.listToMaybe (reverse (Draft.picks seat))
    Spec.assertBool s (fmap changed mid /= mid) "another draft"
    Spec.assertBool s (Maybe.isJust (mid >>= pickOf)) "picks"
    Spec.assertEqWith s "the same pick" (mid >>= pickOf . changed) (mid >>= pickOf)

  Spec.it s "deep in two colours takes their card over a slightly better one, but not at pick 2" $ do
    cards <- table [(3, "Grizzly Bears"), (3, "Savannah Lions"), (2, "Llanowar Elves"), (4, "Shock"), (3, "Ornithopter"), (7, "Unsummon")]
    let front = fmap (marked . show) [3, 4 :: Int]
        held n = take n (cycle (fmap (marked . show) [1, 2 :: Int]))
        after n = Draft.choice cards front (held n)
    Spec.assertEqWith s "its colours" (Draft.colors cards (held 9)) (Set.fromList [Color.White, Color.Green])
    Spec.assertEqWith s "pick 2" (after 1) (Just (marked "4"))
    Spec.assertEqWith s "pick 4" (after 3) (Just (marked "4"))
    Spec.assertEqWith s "pick 10" (after 9) (Just (marked "3"))
    Spec.assertEqWith s "far better" (Draft.choice cards (marked "6" : front) (held 9)) (Just (marked "6"))
    let share card = fmap (\c -> Draft.worth 15 (Draft.colors cards (held 14)) c - toRational (fst c)) (Map.lookup (marked card) cards)
    Spec.assertEqWith s "on colour, off colour and colourless" (fmap share ["3", "4", "5"]) [Just 4, Just 0, Just 2]
    Spec.assertEqWith s "the bonus" (fmap Draft.bonus [1, 4, 5, 10, 15, 45]) [0, 0, 1, 2.5, 4, 4]

  Spec.it s "breaks ties by rating, then name, then number, and picks an unknown card last" $ do
    cards <- table [(0, "Shock"), (0, "Unsummon"), (0, "Giant Growth"), (0, "Giant Growth")]
    let order front = Draft.choice cards (fmap marked front) []
    Spec.assertEq s (fmap order [["1", "2", "3"], ["2", "1"], ["4", "3"], ["9", "2"], ["9"], []]) [Just (marked "3"), Just (marked "1"), Just (marked "3"), Just (marked "2"), Just (marked "9"), Nothing]

  Spec.it s "round-trips in the middle of a round" $
    CommonSpec.assertValuesCodec s Draft.codec (played Map.empty small)

  Spec.it s "a draft of every set leaves each card in one pool, each pool a legal deck, few of them splashing" $ do
    paths <- Boosters.listRoot (Boosters.rootIn dataRoot)
    plenty <- sound (Limited.basics registry)
    check <- Legality.named dataRoot (Text.pack "limited") >>= either (Spec.assertFailure s . Text.unpack) pure
    splashes <- Traversable.for (Map.toList paths) $ \(code, path) -> do
      booster <- loaded path
      (_, packs, states) <- drafted booster
      let about = (Text.unpack code <>)
          pools = Foldable.foldl' (\_ draft -> fmap Draft.picks (Draft.seats draft)) [] states
          opened = Foldable.concat (Foldable.concat packs)
      Spec.assertEqWith s (about "'s pack sizes") (Set.size (Set.fromList (fmap Foldable.length (Foldable.concat packs)))) 1
      Spec.assertEqWith s (about "'s cards") (List.sort (Foldable.concat pools)) (List.sort opened)
      Spec.assertEqWith s (about "'s pool sizes") (fmap Foldable.length pools) (replicate 8 (div (Foldable.length opened) 8))
      Traversable.for pools $ \mine -> do
        (held, _) <- sound (Limited.pool registry mine)
        let deck = Limited.build (Limited.rarityIn booster) plenty held
        Spec.assertEqWith s (about "'s violations") (check GameSettings.plain (Just (Legality.poolOf (Deck.fromCards held))) deck) []
        pure (splash deck)
    let all' = Foldable.concat splashes
    Spec.assertBool s (Foldable.length (filter (<= 3) all') * 10 >= Foldable.length all' * 9) "nine in ten splash 3 cards or fewer"
