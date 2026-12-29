{-# LANGUAGE Safe #-}

module Parun.Types.AbilityTriggered where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.Card as Card
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TriggerSource as TriggerSource
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TriggeringMove as TriggeringMove

-- | CR 603.2: an ability triggered: what it hangs on, its controller, and the
-- ability itself.
--
-- `source` and `ability` together say which ability it was: one object can bear
-- two triggered abilities keyed on the same event. The ability is a VALUE and
-- not an index for the reasons on Parun.Types.TriggerEntry.
--
-- `source` is a TriggerSource and not an object id, so that a SOURCELESS
-- inherent ability (CR 726.2's monarch pair, CR 702.179d's speed increase, CR
-- 729.1's rad counters) gets a record too, told apart by `controller`.
data AbilityTriggered = MkAbilityTriggered
  { source :: TriggerSource.TriggerSource,
    controller :: PlayerId.PlayerId,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    -- | CR 603.3: the ability as an object on the stack, under the id
    -- Parun.Engine.Engine.reactions reserved as it triggered; Nothing for a
    -- record that is only a "triggers only once" key.
    stackObject :: Maybe ObjectId.ObjectId,
    -- | The objects whose move caused the ability to trigger, by move: CR
    -- 508.3's attackers and CR 603.6a's entrants; no other move is recorded,
    -- and a move that caused nothing has no key. Strict, since the log keeps
    -- it and it is read off the boards its event left.
    causers :: !(Map.Map TriggeringMove.TriggeringMove (Set.Set ObjectId.ObjectId)),
    -- | CR 612.1: `ability` as its source's copiable values print it, frozen
    -- as it triggered, where a text change had rewritten it, and Nothing
    -- where none had (Parun.Engine.Projection.unrewrittenTriggeredAbility). What a
    -- per-turn memory of the ability is keyed by, a text change leaving it the
    -- same ability.
    printed :: !(Maybe (TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card))),
    -- | CR 607.5: the acquisition the ability came with on its source, frozen
    -- as it triggered (Parun.Engine.Event.Limit.acquisitionOfPending), and what a
    -- per-turn or per-game memory of the ability is keyed by beside `printed`.
    acquisition :: !Acquisition.Acquisition
  }
  deriving (Eq, Ord, Show)
