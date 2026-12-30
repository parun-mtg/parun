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
-- `controller` is who controlled the spell or ability that created it, as it
-- RESOLVED (CR 603.7d-f), or, for a static ability that lets a player take an
-- action, the object as the action was taken (CR 603.7g). `bindings` is the
-- environment captured at that moment, less the objects the ability never
-- mentions (CR 609.7a), so "that card" survives the resolution (CR 603.7c).
--
-- `expiry` is CR 603.7b's stated duration. Nothing fires once, or a boon's uses,
-- and is removed as the last one fires. Just keeps the entry armed through firing until a sweep ends it,
-- except Expiry.WhenUsed and Expiry.WhenPaid (CR 116.2c), which keep the one
-- shot.
--
-- An entry whose `window` names a turn now behind us can no longer fire, and
-- settleOnsets retires it whatever its duration says.
data DelayedTrigger = MkDelayedTrigger
  { ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    bindings :: Map.Map SlotName.SlotName Binding.Binding,
    -- | CR 607.2d / 608.2h: the source's choices at creation, read in place of its later ones.
    choices :: SourceChoices.SourceChoices,
    -- | CR 603.7 / 113.7a: the delayed abilities this one can arm by name, frozen at creation.
    delayed :: Map.Map AbilityName.AbilityName (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | Which turns this entry may fire on, AnyTurn being CR 603.7a's floor.
    window :: TurnWindow.TurnWindow,
    expiry :: Maybe Expiry.Expiry,
    -- | CR 603.7a: the moment this ability was CREATED, not when it fires or reaches the stack.
    --
    -- From the counter Object.turnedOverAt comes from, so CR 701.27g/701.28f
    -- can compare the two.
    createdAt :: Timestamp.Timestamp,
    -- | CR 603.12 / 610.3b: the first event group after creation, when a reflexive one triggered.
    armedIn :: EventGroup.EventGroup,
    -- | Whether this entry is a boon, and with how many uses left.
    kind :: DelayedKind.DelayedKind
  }
  deriving (Eq, Ord, Show)
