{-# LANGUAGE Safe #-}

module Parun.Types.AbilityTriggered where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Card as Card
import qualified Parun.Types.EventGroup as EventGroup
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TriggerAudience as TriggerAudience
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove

-- | CR 603.2: an ability triggered.
--
-- `source` and `ability` together say which ability it was: one object can bear
-- two triggered abilities keyed on the same event. The ability is a value,
-- never an index (Parun.Types.TriggerEntry).
--
-- `source` is a TriggerSource so that a SOURCELESS inherent ability (CR 726.2,
-- CR 702.179d, CR 729.1) gets a record too, told apart by `controller`.
data AbilityTriggered = MkAbilityTriggered
  { source :: TriggerSource.TriggerSource,
    controller :: PlayerId.PlayerId,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    -- | CR 603.3: its reserved id on the stack; Nothing for a mere "triggers only once" key.
    stackObject :: Maybe ObjectId.ObjectId,
    -- | The objects whose move triggered it, by move: only CR 508.3's and CR 603.6a's.
    --
    -- Strict: the log keeps it, and it is read off the boards its event left.
    causers :: !(Map.Map TriggeringMove.TriggeringMove (Set.Set ObjectId.ObjectId)),
    -- | CR 612.1: `ability` before any text change, keying its per-turn memory; else Nothing.
    printed :: !(Maybe (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))),
    -- | CR 607.5: its acquisition as it triggered, which its memory is keyed by beside `printed`.
    acquisition :: !Acquisition.Acquisition,
    -- | Who is shown the ability, as TriggeredAbilitySource.audience; Nothing for every seat.
    audience :: !(Maybe TriggerAudience.TriggerAudience),
    -- | CR 603.2: the event it triggered on, which is when it triggered; Nothing where none fired it.
    firedIn :: !(Maybe EventGroup.EventGroup)
  }
  deriving (Eq, Ord, Show)
