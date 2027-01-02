{-# LANGUAGE Safe #-}

module Parun.Types.ThrownDie where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerId as PlayerId

-- | One die a roll kept, beside the result the instruction reads.
data ThrownDie = MkThrownDie
  { -- | CR 706.2b: who threw its final natural result.
    thrower :: PlayerId.PlayerId,
    -- | CR 706.2: the natural result of its first roll and who threw it, none where a coin gave it.
    first :: [(PlayerId.PlayerId, Natural.Natural)],
    -- | CR 706.2: the natural result it shows now, Nothing where a coin gave it.
    natural :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
