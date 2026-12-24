{-# LANGUAGE Safe #-}

module Parun.Codec.TurnRegisters where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Codec.AbilityTriggered as AbilityTriggered
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.ActivatedAbility as ActivatedAbility
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.CastFromZone as CastFromZone
import qualified Parun.Codec.Combat as Combat
import qualified Parun.Codec.DrawKind as DrawKind
import qualified Parun.Codec.EndTurnSignal as EndTurnSignal
import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.FreeCast as FreeCast
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.LoggedEvent as LoggedEvent
import qualified Parun.Codec.ModifiedRoll as ModifiedRoll
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PastActivation as PastActivation
import qualified Parun.Codec.PastRoll as PastRoll
import qualified Parun.Codec.Phase as Phase
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.Codec.TurnOpening as TurnOpening
import qualified Parun.Codec.TurnResume as TurnResume
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EndTurnSignal as EndTurnSignal.Type
import qualified Parun.Types.LoopTrail as LoopTrail
import qualified Parun.Types.TurnRegisters as TurnRegisters
import qualified Parun.Types.TurnResume as TurnResume.Type

-- | 'Fields.required' for the fields no turn can be missing -- `activePlayer`,
-- `phase` -- and for `turnNumber`, a position whose zero is not an absence,
-- and `remaining`, which is the rest of the turn and not a collection that
-- happens to be empty. `combat` stays required too, and costs almost nothing
-- now that Parun.Codec.Combat defaults its own fields: a cleared combat (CR
-- 511.3) writes @{"struckFirst":null}@. Everything else is 'Fields.defaulted',
-- for Parun.Codec.GameState's reasons.
codec :: Codec.Codec TurnRegisters.TurnRegisters
codec =
  Fields.object $
    ( \activePlayer phase remaining phasesReversed stack stackedIn priority passed combat events stackCaused scannedThrough damageScannedThrough turnNumber turnAnchor extraTurnUnderWay asTurnBegan endTurnSignal drawsThisTurn couldAttackThisTurn wouldCreateTokens wouldDraw activatedThisTurn activationsThisTurn castPermissionsUsedThisTurn rollModifiersUsedThisTurn freeCastsUsedThisTurn instructionsTakenThisTurn rollsThisTurn notedThisTurn turnResume ->
        TurnRegisters.MkTurnRegisters
          { TurnRegisters.activePlayer = activePlayer,
            TurnRegisters.phase = phase,
            TurnRegisters.remaining = remaining,
            TurnRegisters.phasesReversed = phasesReversed,
            TurnRegisters.stack = stack,
            TurnRegisters.stackedIn = stackedIn,
            TurnRegisters.priority = priority,
            TurnRegisters.passed = passed,
            TurnRegisters.combat = combat,
            TurnRegisters.events = events,
            TurnRegisters.stackCaused = stackCaused,
            TurnRegisters.scannedThrough = scannedThrough,
            TurnRegisters.damageScannedThrough = damageScannedThrough,
            TurnRegisters.turnNumber = turnNumber,
            TurnRegisters.turnAnchor = turnAnchor,
            TurnRegisters.extraTurnUnderWay = extraTurnUnderWay,
            TurnRegisters.asTurnBegan = asTurnBegan,
            TurnRegisters.endTurnSignal = endTurnSignal,
            TurnRegisters.drawsThisTurn = drawsThisTurn,
            TurnRegisters.couldAttackThisTurn = couldAttackThisTurn,
            TurnRegisters.wouldCreateTokens = wouldCreateTokens,
            TurnRegisters.wouldDraw = wouldDraw,
            TurnRegisters.activatedThisTurn = activatedThisTurn,
            TurnRegisters.activationsThisTurn = activationsThisTurn,
            TurnRegisters.castPermissionsUsedThisTurn = castPermissionsUsedThisTurn,
            TurnRegisters.rollModifiersUsedThisTurn = rollModifiersUsedThisTurn,
            TurnRegisters.freeCastsUsedThisTurn = freeCastsUsedThisTurn,
            TurnRegisters.instructionsTakenThisTurn = instructionsTakenThisTurn,
            TurnRegisters.rollsThisTurn = rollsThisTurn,
            TurnRegisters.notedThisTurn = notedThisTurn,
            TurnRegisters.turnResume = turnResume,
            -- Loop-local (Parun.Types.LoopTrail).
            TurnRegisters.loopTrail = LoopTrail.empty
          }
    )
      <$> Fields.required "activePlayer" PlayerId.codec TurnRegisters.activePlayer
      <*> Fields.required "phase" Phase.codec TurnRegisters.phase
      <*> Fields.required "remaining" (Common.seq Phase.codec) TurnRegisters.remaining
      <*> Fields.defaulted "phasesReversed" False Common.boolean TurnRegisters.phasesReversed
      <*> Fields.defaulted "stack" [] (Common.list ObjectId.codec) TurnRegisters.stack
      <*> Fields.defaulted "stackedIn" Map.empty (Common.naturalMap ObjectId.codec EventGroup.codec) TurnRegisters.stackedIn
      <*> Fields.defaulted "priority" Nothing (Common.maybe PlayerId.codec) TurnRegisters.priority
      <*> Fields.defaulted "passed" Set.empty (Common.set PlayerId.codec) TurnRegisters.passed
      <*> Fields.required "combat" Combat.codec TurnRegisters.combat
      <*> Fields.defaulted "events" Seq.empty (Common.seq LoggedEvent.codec) TurnRegisters.events
      <*> Fields.defaulted "stackCaused" Set.empty (Common.set EventGroup.codec) TurnRegisters.stackCaused
      <*> Fields.defaulted "scannedThrough" 0 Common.natural TurnRegisters.scannedThrough
      <*> Fields.defaulted "damageScannedThrough" 0 Common.natural TurnRegisters.damageScannedThrough
      <*> Fields.required "turnNumber" Common.natural TurnRegisters.turnNumber
      <*> Fields.defaulted "turnAnchor" Nothing (Common.maybe PlayerId.codec) TurnRegisters.turnAnchor
      <*> Fields.defaulted "extraTurnUnderWay" Nothing (Common.maybe Timestamp.codec) TurnRegisters.extraTurnUnderWay
      <*> Fields.defaulted "asTurnBegan" Nothing (Common.maybe TurnOpening.codec) TurnRegisters.asTurnBegan
      <*> Fields.defaulted "endTurnSignal" EndTurnSignal.Type.Running EndTurnSignal.codec TurnRegisters.endTurnSignal
      <*> Fields.defaulted "drawsThisTurn" Map.empty (Common.naturalMap PlayerId.codec (Common.seq ObjectId.codec)) TurnRegisters.drawsThisTurn
      <*> Fields.defaulted "couldAttackThisTurn" Set.empty (Common.set ObjectId.codec) TurnRegisters.couldAttackThisTurn
      <*> Fields.defaulted "wouldCreateTokens" Set.empty (Common.set PlayerId.codec) TurnRegisters.wouldCreateTokens
      <*> Fields.defaulted "wouldDraw" Set.empty (Common.set (Common.tuple PlayerId.codec DrawKind.codec)) TurnRegisters.wouldDraw
      <*> Fields.defaulted "activatedThisTurn" Map.empty (Common.naturalMap ObjectId.codec (Common.repeats (Common.tuple Acquisition.codec (ActivatedAbility.codec Card.codec (GrantedAbility.codec Card.codec))))) TurnRegisters.activatedThisTurn
      <*> Fields.defaulted "activationsThisTurn" Seq.empty (Common.seq PastActivation.codec) TurnRegisters.activationsThisTurn
      <*> Fields.defaulted "castPermissionsUsedThisTurn" Map.empty (Common.naturalMap ObjectId.codec (Common.set (Common.tuple Acquisition.codec CastFromZone.codec))) TurnRegisters.castPermissionsUsedThisTurn
      <*> Fields.defaulted "rollModifiersUsedThisTurn" Map.empty (Common.naturalMap ObjectId.codec (Common.set (Common.tuple Acquisition.codec ModifiedRoll.codec))) TurnRegisters.rollModifiersUsedThisTurn
      <*> Fields.defaulted "freeCastsUsedThisTurn" Map.empty (Common.naturalMap ObjectId.codec (Common.set (Common.tuple Acquisition.codec FreeCast.codec))) TurnRegisters.freeCastsUsedThisTurn
      <*> Fields.defaulted "instructionsTakenThisTurn" Seq.empty (Common.seq AbilityTriggered.codec) TurnRegisters.instructionsTakenThisTurn
      <*> Fields.defaulted "rollsThisTurn" Seq.empty (Common.seq PastRoll.codec) TurnRegisters.rollsThisTurn
      <*> Fields.defaulted "notedThisTurn" Map.empty (Common.naturalMap ObjectId.codec (Common.set (Common.tuple Acquisition.codec Common.integer))) TurnRegisters.notedThisTurn
      <*> Fields.defaulted "turnResume" TurnResume.Type.AtStepStart TurnResume.codec TurnRegisters.turnResume
