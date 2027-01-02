{-# LANGUAGE Safe #-}

module Parun.Types.PendingTrigger where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.LoggedEvent as LoggedEvent
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RowSource as RowSource
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggerAudience as TriggerAudience
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 603.3: an ability that has TRIGGERED but is not yet on the stack.
-- Gathered by Parun.Engine.Event.Core at the CR 117.5 boundary, ordered and
-- placed by Parun.Engine.Engine.
--
-- `source` is the object the ability belongs to (CR 113.7), or nothing for an
-- inherent ability (CR 726.2, CR 702.179d). `controller` is who controls the
-- ability (CR 603.3a / CR 726.2).
--
-- `bindings` is what CR 603.7 captured when a delayed ability was armed, under
-- what Parun.Engine.Event.Binding.eventBindings read off the event itself. An
-- object's trigger has only the second. A state trigger (CR 603.8) binds only
-- the object a bystander subject watched, under `became`. The SOURCE binding is
-- stamped later, by Engine.placeOne.
data PendingTrigger = MkPendingTrigger
  { source :: TriggerSource.TriggerSource,
    controller :: PlayerId.PlayerId,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    bindings :: Map.Map SlotName.SlotName Binding.Binding,
    -- | CR 603.7a: when the delayed entry it fired from was created; Nothing if no delayed ability.
    createdAt :: Maybe Timestamp.Timestamp,
    -- | CR 603.2's trigger event as logged; for a CR 603.2c batch, each member matched, in order.
    --
    -- Nothing for a state trigger (CR 603.8), a reflexive one (CR 603.12), one
    -- an effect said triggers (DelayedKind.Forced), a copied chapter and an
    -- inherent ability, none
    -- of which can be a mana ability (CR 605.1b).
    firedBy :: Maybe (NonEmpty.NonEmpty LoggedEvent.LoggedEvent),
    -- | CR 610.3b's "after that ability triggered": the first event group after it triggered.
    --
    -- (data/scenarios/trigger/cr-610-3b-a-crowning-while-palace-jailers-exile-waits-for-the-stack-keeps-the-creature.json,
    -- data/scenarios/trigger/cr-610-3b-a-crowning-before-a-reflexive-exile-reaches-the-stack-keeps-the-creature.json)
    since :: EventGroup.EventGroup,
    -- | CR 113.2c: how many value-identical instances of `ability` the source bore as it triggered.
    --
    -- The allowance a "triggers only once" rider is given
    -- (Parun.Engine.Event.Limit.withinTriggerLimit), since those instances are
    -- equal values.
    copies :: Natural.Natural,
    -- | CR 113.7a: the delayed abilities the source's rules text declared as this TRIGGERED.
    --
    -- Not read at placement: a copy effect applied to the source in between
    -- must not change what the ability's arms create.
    delayed :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 603.3: the stack object's id, reserved by Engine.reactions before CR 603.3b places it.
    stackId :: Maybe ObjectId.ObjectId,
    -- | Who is shown the ability, as TriggeredAbilitySource.audience; Nothing for every seat.
    audience :: Maybe TriggerAudience.TriggerAudience,
    -- | CR 603.2d: what its controller may tap for additional times, an offer per effect.
    --
    -- Spent by Engine.reactions, the additional instances carrying none.
    tapping :: [(RowSource.RowSource, Filter.Filter Keyword.Keyword)]
  }
  deriving (Eq, Ord, Show)
