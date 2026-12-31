{-# LANGUAGE Safe #-}

module Parun.Types.RollTrigger where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.RollKind as RollKind
import qualified Parun.Types.RollReading as RollReading
import qualified Parun.Types.RolledNumber as RolledNumber

-- | CR 706.2: whose die roll, of which kind, came out as which numbers.
data RollTrigger = MkRollTrigger
  { -- | The roller, read against CR 109.5's "you".
    roller :: PlayerRelation.PlayerRelation,
    -- | How the number `reading` names relates to `result`; Exactly, unread, beside Unread.
    comparison :: Comparison.Comparison,
    -- | The number it is compared with.
    result :: RolledNumber.RolledNumber,
    roll :: RollKind.RollKind,
    -- | CR 706.1a: how many sides the die has; Nothing is any die.
    sides :: Maybe Natural.Natural,
    reading :: RollReading.RollReading,
    -- | Which of its roller's dice each turn it must be (Resolute Veggiesaur); Nothing is any.
    nth :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
