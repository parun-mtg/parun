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
    -- | OneOrMore for "is dealt damage": one occurrence per damaged permanent
    -- per simultaneous batch (Ripjaw Raptor's and Fungusaur's rulings), or
    -- one for the batch with wholeBatch.
    -- EachOccurrence for "a source deals damage to": one per damage event, so
    -- per source (Belltower Sphinx).
    batching :: Batching.Batching,
    -- | Under OneOrMore, one occurrence for the whole batch, whichever
    -- permanents it damaged: "one or more creatures ... are dealt damage"
    -- (Magmatic Galleon, CR 603.2c).
    --
    -- Unprinted: beside EachOccurrence; Parun.FilterPositionLintSpec's "CR
    -- 603.2c no card writes wholeBatch beside EachOccurrence" keeps it out.
    wholeBatch :: Bool,
    -- | CR 120.10: only damage over the permanent's bar, "is dealt excess
    -- damage" (Fall of Cair Andros); its amount is the excess.
    excess :: Bool,
    -- | The least damage the trigger event deals, summed over its batch (CR
    -- 603.2c); 0 for any amount (Innocent Bystander's "is dealt 3 or more
    -- damage").
    atLeast :: Natural.Natural,
    -- | FirstTimeEachTurn for Hercules, Olympian Hero's "for the first time
    -- each turn": the turn's first batch damaging the bearer.
    --
    -- Unprinted: beside a Matching recipient, EachOccurrence, wholeBatch or
    -- atLeast; Parun.FilterPositionLintSpec's "CR 603.2 no card writes a
    -- first-time damage trigger beyond its bearer's" keeps it out.
    frequency :: TriggerFrequency.TriggerFrequency
  }
  deriving (Eq, Ord, Show)
