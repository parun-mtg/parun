{-# LANGUAGE Safe #-}

module Parun.Types.ManaRetention where

-- | CR 106.4: whether the player LOSES this mana as a step or phase ends. Rides
-- one unit of mana (Parun.Types.ManaUnit) and the instruction that added it
-- (Parun.Types.ManaAddition). Synthetic Lasting Spring is the unprinted case
-- of the clause on an ACTIVATED mana ability (Parun.ManaSpec's group has the
-- census).
--
-- Not a Parun.Types.ProductionTag: that is decided from the source's
-- properties, and retention comes from the effect's wording.
--
-- Not a Parun.Types.Duration, whose Parun.Types.Expiry machinery sweeps STORED
-- effects: a retained mana unit lives in a pool and is read by
-- Parun.Engine.Mana.emptiedManaPools.
data ManaRetention
  = -- | CR 500.5: the mana empties with the rest of the pool as the step or
    -- phase ends.
    Ordinary
  | -- | CR 514.2: the mana survives every step and phase end until the turn ends,
    -- where the retention itself ends (Parun.Engine.Mana.endManaRetention) and the
    -- CR 500.5 sweep at the next boundary then takes the mana.
    UntilEndOfTurn
  | -- | CR 500.5a, repeated by CR 511.2: the mana survives every step end of the
    -- combat phase, and the retention ends as that PHASE ends -- not at the
    -- beginning of the end of combat step, and not when the end of combat step
    -- ends read as a step. Parun.Engine.Mana.endRetentionAtEndOf is the sweep,
    -- and the CR 500.5 sweep at that same boundary then takes the mana.
    UntilEndOfCombat
  deriving (Bounded, Enum, Eq, Ord, Show)
