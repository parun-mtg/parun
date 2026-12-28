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
import qualified Parun.Legality as Legality
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Play.Draft as Draft
import qualified Parun.Play.DraftSpec as DraftSpec
import qualified Parun.Play.Limited as Limited
import qualified Parun.Play.Sealed as Sealed
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Registry as Registry
import qualified Parun.SealedSpec as SealedSpec
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.Printing as Printing
import qualified Parun.Web.Builder as Builder
import qualified Parun.Web.Drafting as Drafting
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Packs as Packs
import qualified Parun.Web.Tournament as Web.Tournament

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
        pure (cards, packs, DraftSpec.played cards (Draft.new packs))
      -- These commons, as rated so, by number.
      table cards = fmap Map.fromList . Traversable.for (zip [1 :: Int ..] cards) $ \(n, (rating, name)) -> do
        card <- S.cardOf s registry name
        let identity = DraftSpec.marked (show n)
        pure (identity, (rating, (Printing.ofCard card) {Printing.identity = Just identity}))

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
    let front = fmap (DraftSpec.marked . show) [3, 4 :: Int]
        held n = take n (cycle (fmap (DraftSpec.marked . show) [1, 2 :: Int]))
        after n = Draft.choice cards front (held n)
    Spec.assertEqWith s "its colours" (Draft.colors cards (held 9)) (Set.fromList [Color.White, Color.Green])
    Spec.assertEqWith s "pick 2" (after 1) (Just (DraftSpec.marked "4"))
    Spec.assertEqWith s "pick 4" (after 3) (Just (DraftSpec.marked "4"))
    Spec.assertEqWith s "pick 10" (after 9) (Just (DraftSpec.marked "3"))
    Spec.assertEqWith s "far better" (Draft.choice cards (DraftSpec.marked "6" : front) (held 9)) (Just (DraftSpec.marked "6"))
    let share card = fmap (\c -> Draft.worth 15 (Draft.colors cards (held 14)) c - toRational (fst c)) (Map.lookup (DraftSpec.marked card) cards)
    Spec.assertEqWith s "on colour, off colour and colourless" (fmap share ["3", "4", "5"]) [Just 4, Just 0, Just 2]
    Spec.assertEqWith s "the bonus" (fmap Draft.bonus [1, 4, 5, 10, 15, 45]) [0, 0, 1, 2.5, 4, 4]

  Spec.it s "breaks ties by rating, then name, then number, and picks an unknown card last" $ do
    cards <- table [(0, "Shock"), (0, "Unsummon"), (0, "Giant Growth"), (0, "Giant Growth")]
    let order front = Draft.choice cards (fmap DraftSpec.marked front) []
    Spec.assertEq s (fmap order [["1", "2", "3"], ["2", "1"], ["4", "3"], ["9", "2"], ["9"], []]) [Just (DraftSpec.marked "3"), Just (DraftSpec.marked "1"), Just (DraftSpec.marked "3"), Just (DraftSpec.marked "2"), Just (DraftSpec.marked "9"), Nothing]

  Spec.it s "plays a whole draft event at a fixed seed, from first pick to final standings" $ do
    path <- Boosters.listRoot (Boosters.rootIn dataRoot) >>= maybe (Spec.assertFailure s "no such set") pure . Map.lookup (Text.pack "FDN")
    booster <- loaded path
    (cards, packs, _) <- drafted booster
    let entrant (i, opened) = Tournament.MkEntrant (Text.pack ("Bot " <> show i) <$ Monad.guard (i > (0 :: Int))) (Text.pack "Foundations draft") Text.empty opened
        start = Tournament.new (SealedSpec.keyed 3) (Tournament.MkDraft (Text.pack "FDN")) (Difficulty.MkEasy, Persona.MkAggro) (fmap entrant (zip [0 ..] packs))
        builds = sound . Sealed.built registry booster
        -- A pick by two taps on the screen, the page left and opened again
        -- after it.
        step event _ = do
          now <- maybe (Spec.assertFailure s "no draft") (pure . Drafting.new (Text.pack "Foundations draft") cards) (Tournament.draft event)
          let (front, held) = Drafting.yours (Drafting.draft now)
          card <- maybe (Spec.assertFailure s "no pick") pure (Draft.choice cards front held)
          let tap = Drafting.update (Drafting.MkTap (Maybe.fromMaybe 0 (List.elemIndex card front)))
              after = Tournament.drafted (Drafting.draft (tap (tap now))) event
          kept <- either (Spec.assertFailure s . Text.unpack) pure (Web.Tournament.decode (Web.Tournament.encode after))
          Spec.assertEqWith s "kept" kept after
          pure (kept, card)
        -- The event after so many picks, and what they were.
        picking (event, taken) n = fmap (fmap (\card -> taken <> [card])) (step event n)
    (over, mine) <- Foldable.foldlM picking (start, []) [1 .. Foldable.length (Foldable.concat (Foldable.concat (take 1 packs)))]
    Spec.assertEqWith s "on to building" (Maybe.isJust (Tournament.draft over), Tournament.building over) (False, True)
    Spec.assertEqWith s "your pool is your picks" (Tournament.packs <$> Tournament.entrantAt over 0) (Just [mine])
    (held, _) <- sound (Limited.pool registry mine)
    let pools = fmap Tournament.packs (Tournament.entrants over)
        builder = Builder.forEvent (Text.pack "Foundations draft") (Sealed.unbegun registry held) (Builder.new [])
        named = Map.mapKeysWith (+) (Packs.nameOf . Printing.card) held
    Spec.assertEqWith s "the builder's pool" (Builder.held builder) named
    Spec.assertEqWith s "every card in one pool" (List.sort (Foldable.concat (Foldable.concat pools))) (List.sort (Foldable.concat (Foldable.concat packs)))
    list <- builds [mine]
    final <- SealedSpec.playing s registry (foldMap Tournament.packs . Tournament.entrantAt over) builds (Tournament.entered (Tournament.rebuilt list over))
    Spec.assertEqWith s "over" (Tournament.finished final, Foldable.length (Tournament.rounds final)) (True, 3)
    Spec.assertEqWith s "each pool as picked" (fmap Tournament.packs (Tournament.entrants final)) pools
    Spec.assertEqWith s "standings" (fmap (\x -> (Tournament.place x, Tournament.won x + Tournament.lost x)) (Tournament.standings final)) (fmap (\n -> (n, 3)) [1 .. 8])

  Spec.it s "shows the pack as cards, and the picks by colour over their curve" $ do
    cards <- table [(3, "Grizzly Bears"), (3, "Savannah Lions"), (2, "Llanowar Elves"), (4, "Shock"), (3, "Ornithopter"), (0, "Forest")]
    let seat = Draft.MkSeat (fmap DraftSpec.marked ["4"]) [] (fmap DraftSpec.marked ["1", "2", "3", "1", "5", "6"])
        page = Html.toText (Drafting.view (Drafting.new (Text.pack "Test draft") cards (Draft.MkDraft [seat])))
        shows' t = Text.isInfixOf (Text.pack t) page
        at t = Text.length (fst (Text.breakOn (Text.pack t) page))
        headings = ["White \xb7 1", "Green \xb7 3", "Colorless \xb7 1", "Lands \xb7 1"]
    Spec.assertBool s (Foldable.all shows' ["Shock", "Instant", "Shock deals 2 damage to any target.", "Your picks \xb7 6", "2 at mana value 2"]) "the card, and the curve"
    Spec.assertEqWith s "the groups in order" (List.sort (fmap at headings), Foldable.all shows' headings) (fmap at headings, True)
    Spec.assertBool s (not (shows' "Red \xb7")) "none for the pack's own card"
    Spec.assertBool s (at "Llanowar Elves" < at "Grizzly Bears") "by mana value"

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
