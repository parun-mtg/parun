{-# LANGUAGE Safe #-}

-- CR 603.2h: what a triggered ability's rider ("Do this only once each turn")
-- is spent under, and whether its instruction has been taken. Below
-- Parun.Engine.Production, which asks it; the riders spent on triggering are
-- Parun.Engine.Event.Limit's.
module Parun.Engine.InstructionLimit where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import Data.Sequence ((|>))
import qualified Parun.Engine.Game as Game
import qualified Parun.Engine.Turn as Turn
import qualified Parun.Types.AbilityTriggered as AbilityTriggered
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Card as Card.Type
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.GrantedAbility as GrantedAbility.Type
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeredAbilitySource as TriggeredAbilitySource
import qualified Parun.Types.TurnRegisters as TurnRegisters

-- What one instance of a triggered ability is, for the rider's purposes: what
-- it hangs on and which ability it is, plus the controller for a sourceless
-- ability or CR 603.2h's rider. CR 726.2 and CR 702.179d give each player their
-- own instance of one inherent ability with no object to tell them apart
-- (data/scenarios/team's "CR 702.179d each active teammate's speed rises
-- once"), where an object-borne ability is one instance whoever controls it (CR
-- 113.7).
--
-- A grant is told apart by its name, drawn from its granter
-- (Binding.acquiredFrom), so a new granter's grant is unspent (the Well Rested
-- and Tyvar the Bellicose files in data/scenarios). The ability is the one
-- printed, before any text change (CR 612.1; data/scenarios' elvish-warmaster-*
-- text-change pair). An ability copied again is a new one, told apart by its
-- acquisition
-- (docs/decisions/an-ability-copied-again-is-a-new-ability-for-what-is-remembered-of-it.md;
-- data/scenarios/copy/mirage-mirror-copying-whispering-wizard-again-has-a-new-once-each-turn-trigger.json).
type LimitKey = (TriggerSource.TriggerSource, Acquisition.Acquisition, Maybe PlayerId.PlayerId, TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card))

limitKey :: TriggerSource.TriggerSource -> Acquisition.Acquisition -> PlayerId.PlayerId -> TriggeredAbility.TriggeredAbility Card.Type.Card (GrantedAbility.Type.GrantedAbility Card.Type.Card) -> LimitKey
limitKey src acquired ctrl ability =
  ( src,
    Game.rememberedUnder (TriggeredAbility.name ability) acquired,
    case src of
      TriggerSource.Sourceless -> Just ctrl
      TriggerSource.OfObject _ -> case TriggeredAbility.limit ability of
        -- CR 603.2h: a new controller's instance is unspent
        -- (baron-strucker-hydra-overlord-spends-a-taken-instruction-only-for-the-controller-who-took-it).
        TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> Just ctrl
        TriggerLimit.PerTurn (SpentOn.Triggering _) -> Nothing
        TriggerLimit.Unlimited -> Nothing
        TriggerLimit.OncePerGame -> Nothing
        TriggerLimit.SharedByBearers -> Nothing,
    ability
  )

-- The key a record of an ability having triggered, or of its instruction having
-- been taken, spent.
spentKey :: AbilityTriggered.AbilityTriggered -> LimitKey
spentKey record = limitKey (AbilityTriggered.source record) (AbilityTriggered.acquisition record) (AbilityTriggered.controller record) (Maybe.fromMaybe (AbilityTriggered.ability record) (AbilityTriggered.printed record))

-- CR 603.2h: the clause a resolving triggered ability's "Do this only once each
-- turn" qualifies and the record taking it spends, or Nothing when its ability
-- prints no such rider. `controller` is the ability's (CR 603.3a). Only an
-- object-borne ability reaches the stack as a
-- Parun.Types.TriggeredAbilitySource, so the source is always an object.
instructionRecord :: PlayerId.PlayerId -> TriggeredAbilitySource.TriggeredAbilitySource -> Maybe (ClauseIndex.ClauseIndex, AbilityTriggered.AbilityTriggered)
instructionRecord controller src =
  let ability = TriggeredAbilitySource.ability src
   in case TriggeredAbility.limit ability of
        TriggerLimit.PerTurn (SpentOn.TakingInstruction instruction) ->
          Just
            ( instruction,
              AbilityTriggered.MkAbilityTriggered
                { AbilityTriggered.source = TriggerSource.OfObject (TriggeredAbilitySource.source src),
                  AbilityTriggered.controller = controller,
                  AbilityTriggered.ability = ability,
                  AbilityTriggered.stackObject = Nothing,
                  AbilityTriggered.causers = Map.empty,
                  AbilityTriggered.printed = TriggeredAbilitySource.printed src,
                  AbilityTriggered.acquisition = TriggeredAbilitySource.acquisition src,
                  AbilityTriggered.audience = TriggeredAbilitySource.audience src,
                  AbilityTriggered.firedIn = Nothing
                }
            )
        TriggerLimit.PerTurn (SpentOn.Triggering _) -> Nothing
        TriggerLimit.Unlimited -> Nothing
        TriggerLimit.OncePerGame -> Nothing
        TriggerLimit.SharedByBearers -> Nothing

-- CR 603.2h: has this instruction been taken this turn? An instance that
-- triggered before it was taken does nothing as it resolves (Nykthos Paragon's
-- ruling of 2021-06-18), so the resolution asks this as well as
-- withinTriggerLimit.
instructionSpent :: GameState.GameState -> AbilityTriggered.AbilityTriggered -> Bool
instructionSpent gs record =
  Foldable.any ((== spentKey record) . spentKey) (Turn.tallyThisTurn TurnRegisters.instructionsTakenThisTurn gs)

-- CR 603.2h.
instructionTaken :: AbilityTriggered.AbilityTriggered -> GameState.GameState -> GameState.GameState
instructionTaken record gs =
  gs
    { GameState.turn =
        (GameState.turn gs)
          { TurnRegisters.instructionsTakenThisTurn = TurnRegisters.instructionsTakenThisTurn (GameState.turn gs) |> record
          }
    }
