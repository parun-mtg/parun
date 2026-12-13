{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers what no scenario reaches of CR 718 Attractions: the deck's shuffle as
-- Setup.newGame begins a game, a deck list's printings and their lights, and
-- CR 701.51c's replaced entry, whose replacement is seeded by hand. The rest is
-- data/scenarios/attraction.
module Parun.AttractionSpec where

import qualified Control.Monad.Trans.State.Strict as State
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Attraction as Attraction
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Resolve.Common as Resolve
import qualified Parun.Engine.Resolve.Effect as Resolve
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Engine.Stack as Stack
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Filter as Filter.Type
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Uses as Uses
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern
import qualified Parun.Types.ZoneChangeR as ZoneChangeR

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Attraction" $ do
  openSpec s registry
  visitSpec s registry
  openTriggerSpec s registry

-- A printing of `card` with these lights (CR 718.1).
lit :: [Natural.Natural] -> Printing.Printing -> Printing.Printing
lit numbers card = card {Printing.lights = Set.fromList numbers}

-- The two Bumper Cars printings the file uses.
carsA, carsF :: Printing.Printing -> Printing.Printing
carsA = lit [2, 3, 6]
carsF = lit [4, 5, 6]

-- `pid` brings these Attractions, and nothing else.
withAttractions :: PlayerId.PlayerId -> [Printing.Printing] -> GameState.GameState -> GameState.GameState
withAttractions pid printings gs =
  S.runPure S.identityAnswer gs (Setup.createDeck pid (Deck.fromCards Map.empty) {Deck.sideDecks = Map.singleton SideDeck.Attraction (Map.fromListWith (+) (fmap (\p -> (p, 1)) printings))})

-- CR 701.51: opening an Attraction.
openSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
openSpec s registry = Spec.describe s "Open an Attraction" $ do
  Spec.it s "CR 718.2 / 103.3a the Attraction deck is shuffled before the game begins" $ do
    swamp <- S.printingOf s registry "Swamp"
    cars <- S.printingOf s registry "Bumper Cars"
    let (gs, shuffles) = started swamp [carsA cars, carsF cars]
        deck = Attraction.deckOf S.alice gs
    -- Dealt 202a then 202f; the shuffle's reversed answer is what stands.
    Spec.assertEqWith s "CR 103.3a: the shuffle's order is the deck's" (fmap (\x -> Game.lightsOf x gs) deck) [Set.fromList [4, 5, 6], Set.fromList [2, 3, 6]]
    Spec.assertEqWith s "asked once, over exactly the deck" (filter ((== Set.fromList deck) . Set.fromList) shuffles) [reverse deck]
    Spec.assertEqWith s "and three shuffles in all: two libraries and the one deck" (length shuffles) 3

-- Start a game in which alice brings `attractions` beside ten Swamps, answering
-- every shuffle by reversing it. Answers the final board and every shuffle asked.
started :: Printing.Printing -> [Printing.Printing] -> (GameState.GameState, [[ObjectId.ObjectId]])
started swamp attractions =
  let deck = (Deck.fromCards (Map.singleton swamp 10)) {Deck.sideDecks = Map.singleton SideDeck.Attraction (Map.fromListWith (+) (fmap (\p -> (p, 1)) attractions))}
      answering :: Prompt.Prompt r -> State.State [[ObjectId.ObjectId]] r
      answering p = case p of
        Prompt.Shuffle ids -> State.modify' (ids :) >> pure (reverse ids)
        _ -> pure (S.identityAnswer p)
      ((_, after), shuffles) = State.runState (Engine.runGame answering (Setup.emptyGame S.bothPlayers) (Setup.newGame (Resolve.performHandAction Resolve.noSubgame) ((S.alice, deck) :| [(S.bob, Deck.fromCards (Map.singleton swamp 10))]))) []
   in (after, reverse shuffles)

-- The board every visit case starts from: alice controls `attraction` and a
-- Goblin Piker, bob controls a Goblin Piker, and it is alice's precombat main
-- phase. Answers alice's Piker, then bob's, then the Attraction.
visitBoard :: Printing.Printing -> Printing.Printing -> (GameState.GameState, ObjectId.ObjectId, ObjectId.ObjectId, ObjectId.ObjectId)
visitBoard piker attraction =
  let (mine, g1) = S.addPermanent piker S.alice (Setup.emptyGame S.bothPlayers)
      (theirs, g2) = S.addPermanent piker S.bob g1
      (attractionId, g3) = S.addPermanent attraction S.alice g2
   in ( g3
          { GameState.turn =
              (GameState.turn g3)
                { TurnRegisters.phase = Phase.PrecombatMain,
                  TurnRegisters.activePlayer = S.alice,
                  TurnRegisters.priority = Just S.alice
                }
          },
        mine,
        theirs,
        attractionId
      )

-- Run `game` answering each die from `rolls` in turn, every target slot with
-- `target` alone, and everything else as S.identityAnswer does. Answers the
-- final board and the sizes of the dice asked for.
rolling :: [Natural.Natural] -> ObjectId.ObjectId -> GameState.GameState -> Game.Type.Game a -> (GameState.GameState, [Natural.Natural])
rolling rolls target gs game =
  let answering :: Prompt.Prompt r -> State.State ([Natural.Natural], [Natural.Natural]) r
      answering p = case p of
        Prompt.RollDie sides -> do
          (pending, sizes) <- State.get
          case pending of
            face : rest -> State.put (rest, sides : sizes) >> pure face
            [] -> State.put ([], sides : sizes) >> pure 1
        -- FILTERED, NOT BUILT: the offered recipient that is `target`.
        Prompt.ChooseTargets _ _ _ slots -> pure (fmap (Set.filter ((== Just target) . Recipient.objectOf) . snd) slots)
        _ -> pure (S.identityAnswer p)
      ((_, after), (_, asked)) = State.runState (Engine.runGame answering gs game) (rolls, [])
   in (after, reverse asked)

-- CR 718.4: rolling to visit.
visitSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
visitSpec s registry = Spec.describe s "Roll to visit" $ do
  -- #4118: a deck list names a printing by set code and collector number, and
  -- the registry's table supplies its lights.
  Spec.it s "CR 718.1 a deck list's two Bumper Cars printings light their own numbers" $ do
    piker <- S.printingOf s registry "Goblin Piker"
    listed <- DeckList.parse registry (Text.pack "Attraction Deck\n1 Bumper Cars (UNF) 202a\n1 Bumper Cars (UNF) 202f\n") >>= either (S.brokenCorpus s) pure
    let brought = do
          (printing, n) <- Map.toList (Map.findWithDefault Map.empty SideDeck.Attraction (Deck.sideDecks (DeckList.deck listed)))
          _ <- [1 .. n]
          pure printing
    case brought of
      [first, second] -> do
        let (gs, mine, _, firstId) = visitBoard piker first
            (_, both) = S.addPermanent second S.alice gs
            rolled = fst (rolling [2] mine both (Engine.runTurnBasedActions Phase.PrecombatMain >> Engine.settleForPriority))
            visited = Maybe.mapMaybe (\x -> Game.abilitySourceOf x rolled) (TurnRegisters.stack (GameState.turn rolled))
        -- THE GAMEPLAY ASSERTION: 202a lights 2 and 202f does not.
        Spec.assertEqWith s "a 2 visits the first alone" visited [firstId]
        Spec.assertEqWith s "lit as printed" (fmap Printing.lights brought) [Set.fromList [2, 3, 6], Set.fromList [4, 5, 6]]
      _ -> Spec.assertFailure s ("two printings, not " <> show (length brought) <> ": " <> show (DeckList.problems listed))

gamerName :: CardName.CardName
gamerName = CardName.MkCardName (Text.pack "The Most Dangerous Gamer")

-- The battlefield objects whose printed card has this name.
namedOn :: CardName.CardName -> GameState.GameState -> [ObjectId.ObjectId]
namedOn wanted gs = filter (\oid -> fmap Face.name (Game.faceOf oid gs) == Just wanted) (Set.toList (GameState.battlefield gs))

-- The Most Dangerous Gamer's power on this board, the +1/+1 counters its
-- "whenever you open an Attraction" puts on it included.
gamerPower :: GameState.GameState -> [Maybe Integer]
gamerPower gs = fmap (\x -> Projection.powerOf x gs) (namedOn gamerName gs)

-- A floating "an Attraction that would enter the battlefield is exiled instead",
-- seeded straight onto the board: a replaced entry for CR 701.51c's second
-- sentence. Scryfall (o:"can't enter" or o:"would enter") (o:artifact or
-- o:permanent or o:nonland), 2026-09-25, finds only self-replacements and
-- graveyard or library prohibitions; a card stopping an artifact entering from
-- the command zone would replace this fixture.
exileEnteringAttractions :: ObjectId.ObjectId -> ActiveReplacement.ActiveReplacement
exileEnteringAttractions src =
  ActiveReplacement.MkActiveReplacement
    { ActiveReplacement.effect = ReplacementEffect.ZoneChangeR (ZoneChangeR.MkZoneChangeR (ZoneChangePattern.MkZoneChangePattern (Just Zone.Battlefield) (ControllerRelation.Related PlayerRelation.AnyPlayer) (Filter.Type.HasSubtype Subtype.Attraction) Nothing Nothing False) Zone.Exile False False LibraryPosition.defaultValue False Nothing Seq.empty),
      ActiveReplacement.source = src,
      ActiveReplacement.controller = S.bob,
      ActiveReplacement.timestamp = Timestamp.MkTimestamp 0,
      ActiveReplacement.expiry = Expiry.Never,
      ActiveReplacement.uses = Uses.Unlimited,
      ActiveReplacement.origin = ReplacementOrigin.Other,
      ActiveReplacement.condition = Nothing,
      ActiveReplacement.rider = Nothing,
      ActiveReplacement.slots = Map.empty,
      ActiveReplacement.choices = SourceChoices.MkSourceChoices Map.empty Set.empty Nothing Nothing Nothing Acquisition.Own Nothing
    }

-- CR 701.51c: "whenever you open an Attraction".
openTriggerSpec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
openTriggerSpec s registry = Spec.describe s "Whenever you open an Attraction" $ do
  -- The paired board of data/scenarios/attraction's CR 701.51c Gamer scenarios:
  -- the same entry, but a hand-seeded replacement exiles the Attraction instead.
  Spec.it s "CR 701.51c a replaced entry opens nothing that triggers" $ do
    gamer <- S.printingOf s registry "The Most Dangerous Gamer"
    cars <- S.printingOf s registry "Bumper Cars"
    let (spellId, gs) = S.spellOnStack gamer S.alice (withAttractions S.alice [carsA cars] (Setup.emptyGame S.bothPlayers))
        replaced = S.runPure S.identityAnswer (S.addReplacement (exileEnteringAttractions spellId) gs) (Stack.resolveTop >> Engine.priorityLoop)
    Spec.assertEqWith s "CR 701.51c: the Gamer is still a 2/2" (gamerPower replaced) [Just 2]
    Spec.assertEqWith s "and Bumper Cars went to exile" (length (Game.zoneMembers Zone.Exile S.alice replaced)) 1
