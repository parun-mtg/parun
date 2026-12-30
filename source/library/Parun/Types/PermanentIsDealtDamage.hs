{-# LANGUAGE Safe #-}

module Parun.Types.PermanentIsDealtDamage where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

-- | CR 120.3 / 603.2c: which permanent's damage fires the ability, and whether
-- each source's damage is its own occurrence.
data PermanentIsDealtDamage = MkPermanentIsDealtDamage
  { dealt :: DealtDamage.DealtDamage ActingPermanent.ActingPermanent,
    -- | CR 603.2c: OneOrMore, once per damaged permanent a batch; EachOccurrence, once per source.
    batching :: Batching.Batching,
    -- | CR 603.2c: under OneOrMore, one occurrence for the whole batch, whatever it damaged.
    --
    -- Unprinted: beside EachOccurrence; Parun.FilterPositionLintSpec's "CR
    -- 603.2c no card writes wholeBatch beside EachOccurrence" keeps it out.
    wholeBatch :: Bool,
    -- | CR 120.10: only excess damage, which is then the amount.
    excess :: Bool,
    -- | CR 603.2c: the least damage the trigger event deals, summed over its batch.
    atLeast :: Natural.Natural,
    -- | FirstTimeEachTurn for "for the first time each turn": the first batch damaging the bearer.
    --
    -- Unprinted: beside a Matching recipient, EachOccurrence, wholeBatch or
    -- atLeast; Parun.FilterPositionLintSpec's "CR 603.2 no card writes a
    -- first-time damage trigger beyond its bearer's" keeps it out.
    frequency :: TriggerFrequency.TriggerFrequency
  }
  deriving (Eq, Ord, Show)
