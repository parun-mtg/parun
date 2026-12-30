{-# LANGUAGE Safe #-}

module Parun.Types.RollTrigger where

import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RolledNumber as RolledNumber

-- | CR 706.2: whose die roll, of which kind, came out as which numbers.
data RollTrigger = MkRollTrigger
  { -- | The roller, read against CR 109.5's "you".
    roller :: PlayerRelation.PlayerRelation,
    -- | How the number `reading` names relates to `result`.
    comparison :: Comparison.Comparison,
    -- | The number it is compared with.
    result :: RolledNumber.RolledNumber,
    roll :: RollKind.RollKind,
    reading :: RollReading.RollReading
  }
  deriving (Eq, Ord, Show)
