{-# LANGUAGE Safe #-}

module Parun.Types.PermanentActed where

import qualified Parun.Types.PermanentAction as PermanentAction

-- | CR 603.2: a permanent performed a Parun.Types.PermanentAction. The
-- parameters are what the act carries on the event, or what a trigger asks of
-- it:
--
-- - `permanent`: the actor's id, or a Parun.Types.ActingPermanent on the
--   trigger.
-- - `revealed`: the card CR 701.44a's explore revealed, or a Filter on it.
-- - `spent`: the mana CR 702.24a's cumulative upkeep payment spent, on the
--   event only.
-- - `payer`: every player who paid (who did not, for a declined CR 702.24a
--   cumulative upkeep), CR 701.44a's controller of a permanent that explored,
--   CR 702.184a's controller of the station ability, who mutated or augmented it,
--   or the relation the payer must hold.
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
