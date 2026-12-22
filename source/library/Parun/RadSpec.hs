{-# LANGUAGE GADTs #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers: Parun.Engine.Rad (CR 729, "Rad Counters"), PlayerCounterKind.Rad on
-- Player.counters (CR 122.1i), Parun.Engine.Quantity's PlayerCounters arm, the
-- MillTally that Parun.Engine.Resolve's Mill arm binds,
-- Effect.RemovePlayerCounters, and CR 729.1a's LifeLossCause.ByRadiation with the
-- LifeLossRewrite.GainInstead that reads it.
--
-- Gameplay-level. The Master, Transcendent is the producer -- {1}{B}{G}{U}
-- Legendary Artifact Creature, "When The Master enters, target player gets two
-- rad counters" -- cast off four lands, so the counters that rule 729.1's ability
-- then eats were put there by a card rather than written into the state. It is
-- also the pool's first card to give a TARGET player counters, which is why it
-- aims at bob: a recipient plumbed to the resolving controller would put them on
-- alice instead and pass a test that named neither.
--
-- The Master's OTHER ability -- "{T}: Put target creature card in a graveyard
-- that was milled this turn onto the battlefield under your control. It's a
-- green Mutant with base power and toughness 3/3." -- has the last group, since
-- rule 729.1's own mill is what stocks the graveyard it reads (CR 701.17a,
-- Filter.LeftLibraryThisTurn).
--
-- The groups after the first arrange the counters directly (S.addPlayerCounter),
-- because what they vary is the LIBRARY -- how many nonland cards the mill turned
-- up -- and casting the producer again would prove nothing new about that.
module Parun.RadSpec where

import qualified Data.Foldable as Foldable
import qualified GHC.Stack as Stack
import qualified Parun.Engine.Activate as Activate
import qualified Parun.Engine.Engine as Engine
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Setup as Setup
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Support as S
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Face as Face
import qualified Parun.Types.GameEvent as GameEvent
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Printing as Printing
import qualified Parun.Types.StepBegan as StepBegan
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
spec s registry = Spec.describe s "Rad counters" $ do
  abilitySpec s registry

-- CR 729.1's ability on its own, over the boards that vary what the mill finds.
abilitySpec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> Registry.Registry m -> n ()
abilitySpec s registry = Spec.describe s "CR 729.1's inherent ability" $ do
  -- CR 603.4's intervening "if". A player with none does not trigger at all.
  Spec.it s "CR 729.1 a player with no rad counters mills nothing" $ do
    bolt <- S.printingOf s registry "Lightning Bolt"
    let stocked = libraryTopped [bolt, bolt] S.alice (Setup.emptyGame S.bothPlayers)
        after = S.runPure S.identityAnswer (precombatMainOf S.alice stocked) (Engine.runStep >> Engine.priorityLoop)
    Spec.assertEqWith s "the library is untouched" (Foldable.length (Game.zoneMembers Zone.Library S.alice after)) 2
    Spec.assertEqWith s "and no life is lost" (S.lifeOf S.alice after) (Just 20)
    -- CR 603.4 is checked as the event OCCURS, so the ability is never PLACED at
    -- all -- a difference other players can see, and one that survives the CR
    -- 608.2a recheck doing the same job on resolution. Read at the settle point,
    -- because Engine.runStep's own priority round would have resolved it away.
    Spec.assertEqWith s "and no ability went on the stack at all" (Foldable.length (TurnRegisters.stack (GameState.turn (settledAtPrecombatMain S.alice stocked)))) 0
  -- The same reading in the positive direction, so the case above cannot pass by
  -- the ability never existing.
  Spec.it s "CR 603.4 a player WITH rad counters does put it on the stack" $ do
    bolt <- S.printingOf s registry "Lightning Bolt"
    let base = S.addPlayerCounter PlayerCounterKind.Rad 1 S.alice (Setup.emptyGame S.bothPlayers)
        stocked = libraryTopped [bolt, bolt] S.alice base
    Spec.assertEqWith s "one ability on the stack" (Foldable.length (TurnRegisters.stack (GameState.turn (settledAtPrecombatMain S.alice stocked)))) 1

-- alice activates The Master's one activated ability and everything resolves.
-- S.identityAnswer picks the least recipient offered, which is deliberately NOT
-- the milled card -- see the group's note.
activated :: (Stack.HasCallStack) => ObjectId.ObjectId -> Printing.Printing -> GameState.GameState -> GameState.GameState
activated masterId master gs =
  S.runPure S.identityAnswer gs (Activate.activateAbility S.alice masterId (theReanimation master) >> Engine.priorityLoop)

-- The Master's sole activated ability, off its printed face.
theReanimation :: (Stack.HasCallStack) => Printing.Printing -> ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)
theReanimation printing = case Face.activatedAbilities (S.combinedFace printing) of
  ability : _ -> ability
  [] -> error "Parun.RadSpec: The Master, Transcendent has no activated ability"

-- The given printings in pid's library, FIRST ONE ON TOP -- S.addLibraryCard
-- puts each new card at the front, so the list is laid down back to front.
libraryTopped :: [Printing.Printing] -> PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
libraryTopped printings pid gs = Foldable.foldl' (\g p -> snd (S.addLibraryCard p pid g)) gs (reverse printings)

-- The board just after pid's precombat main phase began, settled for priority:
-- the moment CR 603.4 has decided whether rule 729.1's ability is on the stack,
-- and before any priority round could resolve it away. The StepBegan record is
-- staged directly, as Parun.TriggerSpec's StepBegins cases stage theirs, because
-- Engine.runStep writes it and then runs that very priority round.
settledAtPrecombatMain :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
settledAtPrecombatMain pid gs =
  let staged = S.withEvents [GameEvent.StepBegan (StepBegan.MkStepBegan Phase.PrecombatMain pid)] (precombatMainOf pid gs)
   in S.runPure S.identityAnswer staged Engine.settleForPriority

-- A board sitting in pid's precombat main phase, the moment CR 729.1 names.
precombatMainOf :: PlayerId.PlayerId -> GameState.GameState -> GameState.GameState
precombatMainOf pid gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.phase = Phase.PrecombatMain,
            TurnRegisters.activePlayer = pid,
            TurnRegisters.priority = Just pid
          }
    }
