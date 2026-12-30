{-# LANGUAGE Safe #-}

module Parun.Types.RepeatIf where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.SlotName as SlotName

-- | The printed "if [condition], [instructions] and repeat this process", where
-- no player chooses whether to go again.
data RepeatIf effect = MkRepeatIf
  { -- | The process, run in written order (CR 608.2c) before each check.
    process :: Seq.Seq effect,
    -- | Asked after each run of the process, against the state it left.
    condition :: Condition.Condition,
    -- | What the "if" does before the next run; a slot only this binds survives the rescope.
    ifHolds :: Seq.Seq effect,
    -- | CR 608.2c: process slots joined across every run; every other keeps only the last run's.
    across :: Set.Set SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
