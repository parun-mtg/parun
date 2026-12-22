{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- | CR 904, the Archenemy variant: Parun.Engine.Archenemy and Parun.Engine.Scheme,
-- with Parun.Types.TriggerCondition's TurnedUpOffDeck and Parun.Types.Effect's
-- Abandon and SetInMotion.
module Parun.ArchenemySpec where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Archenemy as Archenemy
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Deck as Deck
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Prompt as Prompt
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.TurnRegisters as TurnRegisters

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Parun.Engine.Archenemy" $ do
  -- CR 500.7 / 611.2a / 101.2: All in Good Time ("When you set this scheme in
  -- motion, take an extra turn after this one. Schemes can't be set in motion
  -- that turn." -- Oracle verified on Scryfall 2026-09-28). Look Skyward and
  -- Despair is next in the deck: the extra turn's CR 904.9 action sets nothing
  -- in motion, and the prohibition ends with that turn, so alice's next
  -- ordinary turn sets Look Skyward in motion and makes its Dragon.
  Spec.it s "CR 904.9 no scheme is set in motion during All in Good Time's extra turn, and one is on alice's next turn" $ do
    board <- schemeBoard s registry ["All in Good Time", "Look Skyward and Despair"]
    let start =
          (inMain S.alice board)
            { GameState.turn =
                (GameState.turn (inMain S.alice board))
                  { TurnRegisters.remaining = S.phasesAfter Phase.PrecombatMain
                  }
            }
        atExtra = throughTurn start
        afterExtra = throughTurn atExtra
        afterNext = throughTurn (throughTurn afterExtra)
    Spec.assertEqWith s "during the extra turn nothing was set in motion, so alice has no Dragon" (creaturesOf S.alice afterExtra) []
    Spec.assertEqWith s "and Look Skyward and Despair is still on top" (names (Archenemy.deckOf S.alice afterExtra) afterExtra) ["Look Skyward and Despair", "All in Good Time"]
    Spec.assertEqWith s "on alice's next turn it is set in motion and makes its 5/5 Dragon" (fmap (\x -> S.powerToughnessOf x afterNext) (creaturesOf S.alice afterNext)) [Just (5, 5)]
    Spec.assertEqWith s "the extra turn is turn 2 and alice's, and the last read follows alice's turn 4" (fmap (\g -> (TurnRegisters.turnNumber (GameState.turn g), TurnRegisters.activePlayer (GameState.turn g))) [atExtra, afterNext]) [(2, S.alice), (5, S.bob)]

-- A two-player board with alice's scheme deck stacked in the order named, top
-- first, and twenty Forests in each library. No opening hands are drawn.
schemeBoard :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> Registry.Registry m -> [String] -> m GameState.GameState
schemeBoard s registry order = do
  forest <- S.printingOf s registry "Forest"
  schemes <- traverse (S.printingOf s registry) order
  let alices = (Deck.fromCards (Map.singleton forest 20)) {Deck.sideDecks = Map.singleton SideDeck.Scheme (Map.fromList (fmap (\p -> (p, 1)) schemes))}
      bobs = Deck.fromCards (Map.singleton forest 20)
      built = S.runPure S.identityAnswer (Setup.emptyGame S.bothPlayers) (Setup.createDeck S.alice alices >> Setup.createDeck S.bob bobs)
      rank oid = maybe (Foldable.length order) (\face -> Maybe.fromMaybe (Foldable.length order) (List.elemIndex (Face.name face) (fmap (CardName.MkCardName . Text.pack) order))) (Game.faceOf oid built)
  pure (Game.overSideDecks SideDeck.Scheme (Map.adjust (Seq.sortOn rank) S.alice) built)

-- Step the game until the turn under way has ended and the next has begun.
-- Bounded, so a schedule that never hands off stops rather than looping.
throughTurn :: GameState.GameState -> GameState.GameState
throughTurn gs =
  let go n g =
        if n <= (0 :: Int) || Maybe.isJust (GameState.result g) || TurnRegisters.turnNumber (GameState.turn g) /= TurnRegisters.turnNumber (GameState.turn gs)
          then g
          else go (n - 1) (S.runPure S.identityAnswer g Engine.runStep)
   in go 64 gs

-- `pid`'s precombat main phase with priority and an empty stack.
inMain :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
inMain pid gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.activePlayer = pid,
            TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.priority = Just pid
          }
    }

names :: [ObjectId.ObjectId] -> GameState.GameState -> [String]
names oids gs = Maybe.mapMaybe (\oid -> fmap (Text.unpack . CardName.unwrap . Face.name) (Game.faceOf oid gs)) oids

creaturesOf :: PlayerId.PlayerId -> GameState.GameState -> [ObjectId.ObjectId]
creaturesOf pid gs = filter (\x -> Projection.isCreatureOf x gs) (Projection.controls pid gs)

-- Every Prompt.RandomFirstPlayer answered with its last candidate; everything
-- else is S.identityAnswer's.
lastDrawn :: Prompt.Prompt r -> r
lastDrawn p = case p of
  Prompt.RandomFirstPlayer candidates -> NonEmpty.last candidates
  _ -> S.identityAnswer p
