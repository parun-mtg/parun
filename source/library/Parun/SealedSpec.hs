{-# LANGUAGE Safe #-}

-- Covers Parun.Play.Sealed over the card pool, and a sealed event played with
-- it from its packs to its final standings.
module Parun.SealedSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.Boosters as Boosters
import qualified Parun.DeckList as DeckList
import qualified Parun.Extra.Int as Int
import qualified Parun.Legality as Legality
import qualified Parun.Play.Limited as Limited
import qualified Parun.Play.Match as Match
import qualified Parun.Play.Sealed as Sealed
import qualified Parun.Play.Search.Sample as Sample
import qualified Parun.Play.Series as Series
import qualified Parun.Play.Tournament as Tournament
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Difficulty as Difficulty
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Types.Key as Key
import qualified Parun.Types.Persona as Persona
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Result as Result
import qualified Parun.Web.Builder as Builder
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Tournament as Web.Tournament

-- | A key of its own for each number.
keyed :: Word.Word32 -> Key.Key
keyed n = Key.UnsafeKey (Seq.replicate 8 (15455 + n))

-- | A sealed event of these packs of a set, nothing built.
begun :: Text.Text -> Key.Key -> [[PrintingIdentity.PrintingIdentity]] -> Tournament.Tournament
begun set key packs =
  let entrant n = Tournament.MkEntrant (Just (Text.pack ("Entrant " <> show n))) (Text.pack "Sealed") Text.empty (if n == 0 then packs else []) Map.empty
   in Tournament.new key (Tournament.MkSealed set) (Difficulty.MkEasy, Persona.MkAggro) (fmap entrant [0 .. 7 :: Int])

-- | The deck of a list without a fault.
deckOf :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> Text.Text -> IO Deck.Deck
deckOf s registry list = do
  listed <- DeckList.parse registry list >>= either (S.brokenCorpus s) pure
  Spec.assertEqWith s "bad lines" (DeckList.problems listed) []
  pure (DeckList.deck listed)

-- | An event of packs entered, taken to its end: this round's games played,
-- every seat a random bot, and every other round's the player's without one;
-- the player's sideboarding a land in for each match's second game, and each
-- bot's pool and deck these.
playing :: (Stack.HasCallStack) => Spec.Spec IO n -> Registry.Registry IO -> Natural.Natural -> (Int -> [[PrintingIdentity.PrintingIdentity]]) -> ([[PrintingIdentity.PrintingIdentity]] -> IO Text.Text) -> Tournament.Tournament -> IO Tournament.Tournament
playing s registry only poolOf builds =
  let dealt event = case Tournament.unbuilt event of
        Nothing -> pure event
        Just bot -> do
          let theirs = poolOf bot
          list <- builds theirs
          pure (Tournament.built theirs list event)
      boarded list = do
        deck <- deckOf s registry list
        lands <- Limited.basics registry >>= either (S.brokenCorpus s) pure
        pure (Limited.render registry deck {Deck.cards = Map.unionWith (+) (Deck.cards deck) (Map.fromList (fmap (\land -> (land, 1 :: Natural.Natural)) (take 1 (Map.elems lands))))})
      go event = case Tournament.current event of
        Nothing -> pure event
        Just _ -> do
          ready <- dealt event
          kept <- either (Spec.assertFailure s . Text.unpack) pure (Web.Tournament.decode (Web.Tournament.encode ready))
          Spec.assertEqWith s "kept" kept ready
          case Tournament.current kept of
            Just (round', yours) | [mine, theirs] <- Tournament.lists yours -> do
              let game = Series.number (Tournament.series yours)
                  (deal, after) = Tournament.dealing kept
              Monad.when (game == 1) $ do
                Spec.assertEqWith s "the locked deck" (Just mine) (Tournament.list <$> Tournament.entrantAt event 0)
                Spec.assertEqWith s "the match's own" (Foldable.toList (Series.began (Tournament.series yours))) [mine, theirs]
              now <- if game == 2 then boarded mine else pure mine
              decks <- (NonEmpty.:|) <$> deckOf s registry now <*> fmap pure (deckOf s registry theirs)
              result <-
                if round' /= only
                  then pure (Series.MkWonBy (PlayerId.MkPlayerId 0))
                  else do
                    (outcome, _) <- Match.game registry Nothing Map.empty Sample.known deal 0 [] decks
                    case outcome of
                      Right (Result.Won (winner :| []), _) -> pure (Series.MkWonBy winner)
                      Right _ -> pure Series.MkDrawn
                      Left why -> Spec.assertFailure s (Text.unpack why)
              go (Tournament.report round' game Nothing result (Series.started (Tournament.series yours)) [now, theirs] after)
            _ -> Spec.assertFailure s "no decks to play"
   in go

spec :: (Stack.HasCallStack, MonadIO.MonadIO n) => Spec.Spec IO n -> DataRoot.DataRoot -> Registry.Registry IO -> n ()
spec s dataRoot registry = Spec.describe s "Sealed" $ do
  let sound = (either (S.brokenCorpus s) pure Monad.=<<)
      set = Text.pack "FDN"
      boosters = Boosters.listRoot (Boosters.rootIn dataRoot) >>= maybe (Spec.assertFailure s "no such set") Boosters.load . Map.lookup set >>= either (Spec.assertFailure s . Text.unpack) pure
      -- The packs each entrant opens, and the deck built of some.
      opening = do
        booster <- boosters
        coloured <- sound (Sealed.colouring registry booster)
        pure (Sealed.opened Sealed.count coloured booster, sound . Sealed.built registry Map.empty)

  Spec.it s "opens six packs, others for each entrant and seed" $ do
    (opens, _) <- opening
    let mine = opens (keyed 0) 0
    Spec.assertEqWith s "six" (Foldable.length mine) 6
    Spec.assertEqWith s "each entrant's own" (Set.size (Set.fromList (fmap (opens (keyed 0)) [0 .. 7]))) 8
    Spec.assertBool s (opens (keyed 1) 0 /= mine) "another seed's"

  Spec.it s "CR 100.2b a player builds of their pool alone, and enters with 40 cards but not 39" $ do
    (opens, builds) <- opening
    check <- Legality.named dataRoot (Text.pack "limited") >>= either (Spec.assertFailure s . Text.unpack) pure
    let packs = opens (keyed 0) 0
        forest = CardName.MkCardName (Text.pack "Forest")
        checking builder = do
          deck <- deckOf s registry (Builder.listText builder)
          pure (Builder.checked (fmap Legality.explain (check GameSettings.plain Nothing deck)) Set.empty builder)
        enters builder = let shown = Builder.view builder in Html.labelled (Text.pack "button") (Text.pack "Enter with this deck") shown >>= \path -> Html.handler (Text.pack "click") path shown
        disabled builder = Text.isInfixOf (Text.pack "disabled") (Text.takeWhile (/= '>') (snd (Text.breakOn (Text.pack "primary enter") (Html.toText (Builder.view builder)))))
    (held, missing) <- sound (Limited.pool registry (Foldable.concat packs))
    Spec.assertEqWith s "every card known" missing []
    let bare = Builder.forEvent (Text.pack "Sealed") Map.empty (Sealed.unbegun registry Map.empty held) (Builder.new [])
    Spec.assertEqWith s "the pool" (Foldable.sum (Builder.held bare)) (Foldable.sum held)
    Spec.assertEqWith s "none in the deck" (Builder.deck bare) Map.empty
    empty' <- checking bare
    Spec.assertEqWith s "nor enters" (Builder.refusals empty') [Text.pack "0 cards in the deck, fewer than 40"]
    list <- builds packs
    full <- checking (Builder.forEvent (Text.pack "Sealed") Map.empty list (Builder.new []))
    Spec.assertEqWith s "40" (Foldable.sum (Builder.deck full), Builder.refusals full, disabled full) (40, [], False)
    Spec.assertEqWith s "Enter" (enters full) (Just Builder.MkEnter)
    let land = Maybe.fromMaybe forest (Foldable.find (\card -> Map.member card (Builder.deck full)) Builder.basics)
        fewer = Builder.update (Builder.MkRemove DeckList.Main land) Text.empty full
    Spec.assertEqWith s "until checked again" (Builder.refusals fewer) [Text.pack "Checking the deck\x2026"]
    short <- checking fewer
    Spec.assertEqWith s "39" (Builder.refusals short, disabled short) ([Text.pack "39 cards in the deck, fewer than 40"], True)

  Spec.it s "reports the cards of its packs a later build has none of" $ do
    (opens, _) <- opening
    let packs = opens (keyed 0) 0
        gone = PrintingIdentity.MkPrintingIdentity set (Text.pack "99999")
    none <- sound (Sealed.missing registry (begun set (keyed 0) packs))
    some <- sound (Sealed.missing registry (begun set (keyed 0) ([gone] : packs)))
    Spec.assertEq s (none, some) ([], [gone])

  -- A case for each round played, the whole event being too slow for one.
  Foldable.for_ [1 .. Int.toNaturalSaturating Tournament.length'] $ \only -> Spec.it s ("plays round " <> show only <> " of a whole event at a fixed seed, from packs to final standings") $ do
    (opens, builds) <- opening
    let key = keyed 2
        packs = opens key 0
        bare = begun set key packs
    list <- builds packs
    Spec.assertEqWith s "nothing paired while building" (Tournament.building bare, Tournament.current bare) (True, Nothing)
    let entered = Tournament.entered (Tournament.rebuilt list bare)
    over <- playing s registry only (opens key) builds entered
    Spec.assertEqWith s "over" (Tournament.finished over, Foldable.length (Tournament.rounds over)) (True, 3)
    Spec.assertEqWith s "the player's own" (Tournament.packs <$> Tournament.entrantAt over 0, Tournament.list <$> Tournament.entrantAt over 0) (Just packs, Just list)
    let met = foldMap (fmap Tournament.two . take 1) (Tournament.rounds over)
        built = filter (maybe False (not . Text.null . Tournament.list) . Tournament.entrantAt over) [1 .. 7]
    Spec.assertEqWith s "only the bots met built" (Set.fromList built) (Set.fromList met)
    Foldable.for_ met $ \bot -> do
      theirs <- builds (opens key bot)
      Spec.assertEqWith s "each its own packs' deck" (fmap (\e -> (Tournament.packs e, Tournament.list e)) (Tournament.entrantAt over bot)) (Just (opens key bot, theirs))
    Spec.assertEqWith s "standings" (fmap (\x -> (Tournament.place x, Tournament.won x + Tournament.lost x)) (Tournament.standings over)) (fmap (\n -> (n, 3)) [1 .. 8])
