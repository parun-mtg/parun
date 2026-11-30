{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.RepeatIf where

import qualified Data.Data as Data
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.SlotName as SlotName

-- | The printed "if [condition], [instructions] and repeat this process":
-- Grist, the Hunger Tide's +1. No player chooses whether to go again, which is
-- what separates it from Parun.Types.Effect's Repeat.
--
-- Parametric in the effect for Parun.Types.ForEach's reason.
data RepeatIf effect = MkRepeatIf
  { -- | The process, run in written order (CR 608.2c) before each check.
    process :: Seq.Seq effect,
    -- | Asked after each run of the process, against the state it left.
    condition :: Condition.Condition,
    -- | What the "if" also does before the next run, in written order. A slot
    -- only this binds survives the per-run rescope.
    ifHolds :: Seq.Seq effect,
    -- | CR 608.2c: process slots an instruction after the loop reads joined
    -- across every run, Demonlord Belzenlok's "each card put into your hand
    -- this way"; every other process slot keeps only the last run's.
    across :: Set.Set SlotName.SlotName
  }
  deriving (Data.Data, Eq, Ord, Show)
