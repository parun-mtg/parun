{-# LANGUAGE Safe #-}

-- | CR 500.8: phases added to the turn under way, by an effect or by a rule.
module Parun.Engine.AddedPhases where

import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Parun.Engine.Event.Delayed as Delayed
import qualified Parun.Engine.Expiry as Expiry
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Projection as Projection
import qualified Parun.Engine.Projection.View as Projection
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.AddPhases as AddPhases
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Expiry as Expiry.Type
import qualified Parun.Types.ExtraPhase as ExtraPhase
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseAnchor as PhaseAnchor
import qualified Parun.Types.PhaseGrant as PhaseGrant
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures
import qualified Parun.Types.StoredEffects as StoredEffects
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- CR 500.8: these phases directly after the specified phase, or none when the
-- turn holds no such phase. A combat phase already named by its place in the
-- schedule keeps its name (Turn.recountCombatPhase).
splice :: AddPhases.AddPhases -> GameState.GameState -> GameState.GameState
splice added gs =
  let turn = GameState.turn gs
      begun = Turn.stepsBegun gs
      spliced = Turn.splicePhases added begun (TurnRegisters.phase turn) (TurnRegisters.remaining turn)
      recount = Turn.recountCombatPhase added begun (TurnRegisters.phase turn) (TurnRegisters.remaining turn)
      extended phases = Delayed.recountCombatPhases recount (Expiry.recountCombatPhases recount gs {GameState.turn = turn {TurnRegisters.remaining = phases}})
   in maybe gs extended spliced

-- Aggressive (Bear with Set's Mechanic's rulings of 2019-11-12): the turn's
-- first combat phase is ending, so if an active player controls a creature with
-- aggressive, another follows it directly (CR 500.8) in which no other creature
-- may attack. A rule of the keyword and no trigger. One phase however many have
-- it, and the added one, being no first, adds none.
aggressive :: GameState.GameState -> GameState.GameState
aggressive gs =
  let combats = Foldable.length (filter (== Phase.Combat CombatStep.BeginningOfCombat) (Turn.stepsBegun gs))
      holders = do
        pid <- Turn.activePlayers gs
        oid <- filter (\x -> Projection.controllerOf x gs == Just pid && Projection.isCreatureOf x gs && Projection.hasKeyword Keyword.Aggressive x gs) (Set.toAscList (GameState.battlefield gs))
        pure (pid, oid)
   in case holders of
        (pid, oid) : _
          | combats == 1 ->
              let (timestamp, stamped) = Game.freshTimestamp (splice AddPhases.MkAddPhases {AddPhases.after = PhaseAnchor.ThisPhase, AddPhases.phases = [ExtraPhase.ExtraCombat], AddPhases.grant = PhaseGrant.ThereIs} gs)
                  barring behind =
                    ActiveAttackProhibition.MkActiveAttackProhibition
                      { ActiveAttackProhibition.source = oid,
                        ActiveAttackProhibition.controller = pid,
                        ActiveAttackProhibition.timestamp = timestamp,
                        ActiveAttackProhibition.expiry = Expiry.Type.DuringAddedCombatPhase behind,
                        ActiveAttackProhibition.affected = RestrictedCreatures.Matching (Filter.And [Filter.HasCardType CardType.Creature, Filter.Not (Filter.HasKeyword Keyword.Aggressive)]),
                        ActiveAttackProhibition.aimedAt = Nothing
                      }
                  rows = fmap barring (Maybe.maybeToList (Turn.addedCombatPhase PhaseAnchor.ThisPhase stamped))
               in stamped {GameState.stored = (GameState.stored stamped) {StoredEffects.attackProhibitions = rows <> StoredEffects.attackProhibitions (GameState.stored stamped)}}
        _ -> gs
