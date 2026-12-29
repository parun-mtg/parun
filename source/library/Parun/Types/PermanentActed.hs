{-# LANGUAGE Safe #-}

module Parun.Types.PermanentActed where

import qualified Parun.Types.PermanentAction as PermanentAction

-- | CR 603.2: a permanent performed a Parun.Types.PermanentAction. The
-- parameters are what the act carries, each filled by Parun.Types.GameEvent's
-- PermanentActed, matched by Parun.Types.TriggerCondition's PermanentActs, and
-- mostly empty on Parun.Types.Effect's CounterAndMark:
--
-- - `permanent`: the actor's id, or a Parun.Types.ActingPermanent on the
--   trigger.
-- - `revealed`: the card CR 701.44a's explore revealed, or a Filter on it.
-- - `spent`: the mana CR 702.24a's cumulative upkeep payment spent (Balduvian
--   Fallen's "spent this way"), on the event only.
-- - `payer`: every player who paid (every player who did not, for CR 702.24a's
--   declined cumulative upkeep), or the Parun.Types.PlayerRelation the payer
--   must hold (Hibernation's End's "whenever you pay").
-- - `linked`: the CR 701.43d paragraph an exert was made through, by the name
--   Parun.Types.Exert gives its linked triggers (CR 607.2h).
data PermanentActed revealed spent payer linked permanent = MkPermanentActed
  { action :: PermanentAction.PermanentAction,
    permanent :: permanent,
    revealed :: revealed,
    spent :: spent,
    payer :: payer,
    linked :: linked
  }
  deriving (Eq, Ord, Show)
