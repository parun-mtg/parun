{-# LANGUAGE Safe #-}

module Parun.Types.DelayedTrigger where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Binding as Binding
import qualified Parun.Types.Card as Card
import qualified Parun.Types.DelayedKind as DelayedKind
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnWindow as TurnWindow

-- | CR 603.7: a delayed triggered ability that has been created and is waiting
-- for its trigger event.
--
-- `controller` is the player who controlled the SPELL OR ABILITY that created
-- it, as it RESOLVED (CR 603.7d-f), baked in at arming; for a static ability
-- that lets a player take an action (CR 603.7g, Chancellor of the Forge), the
-- controller of the object as the action was taken. `bindings` is the
-- environment captured at that moment, less the objects the ability never
-- mentions (CR 609.7a), which is how "it" and "that card" (CR 603.7c) survive
-- the resolution that armed the ability.
--
-- `expiry` is CR 603.7b's stated duration. Nothing is that rule's default: fire
-- once, and be removed as it fires; no time-based sweep ends it. Just an expiry
-- keeps the entry armed through firing until one of Parun.Engine.Expiry's
-- sweeps ends it. Two exceptions keep the one shot: Expiry.WhenUsed, swept at
-- cleanup if unfired (Chandra, the Firebrand's "when you next cast ... this
-- turn"), and Expiry.WhenPaid, which CR 116.2c's payment can stop first (Nafs
-- Asp).
--
-- An entry whose `window` names a turn now behind us can no longer fire, and
-- settleOnsets retires it whatever its duration says.
data DelayedTrigger = MkDelayedTrigger
  { ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    bindings :: Map.Map SlotName.SlotName Binding.Binding,
    -- | CR 607.2d / 608.2h: what the source had chosen as this was created, which
    -- its trigger condition reads in place of the source's later choices
    -- (Leori, Sparktouched Hunter's "that type").
    choices :: SourceChoices.SourceChoices,
    -- | CR 603.7 / 113.7a: the delayed abilities this one can arm by name,
    -- frozen as it was created, so it reads its own text whatever its source
    -- has since become.
    delayed :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | Parun.Types.Onset as the game remembers it: which turns this entry may
    -- fire on, AnyTurn being CR 603.7a's floor. WHICH EVENT it fires on is the
    -- ability's own condition.
    window :: TurnWindow.TurnWindow,
    expiry :: Maybe Expiry.Expiry,
    -- | CR 603.7a: the moment this ability was CREATED, not when it fires or
    -- reaches the stack: CR 701.27g/701.28f measure a delayed ability's own
    -- transform or convert from this one. From the counter Object.turnedOverAt
    -- and Object.timestamp come from, so the three compare.
    createdAt :: Timestamp.Timestamp,
    -- | CR 603.12 / 610.3b: the first event group after this entry was
    -- created, which is when a reflexive one triggered: its firing's
    -- PendingTrigger.since.
    armedIn :: EventGroup.EventGroup,
    -- | Whether this entry is a one-time boon, stamped from the arming's
    -- ArmDelayedTrigger.boon.
    kind :: DelayedKind.DelayedKind
  }
  deriving (Eq, Ord, Show)
