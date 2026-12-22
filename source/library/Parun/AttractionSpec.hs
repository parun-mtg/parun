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
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Numeric.Natural as Natural
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Game as Game.Type
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.TurnRegisters as TurnRegisters

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Attraction" $ do
  visitSpec s registry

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
      _ -> Spec.assertFailure s ("two printings, not " <> show (Foldable.length brought) <> ": " <> show (DeckList.problems listed))
