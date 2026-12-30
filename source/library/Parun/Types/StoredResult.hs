{-# LANGUAGE Safe #-}

module Parun.Types.StoredResult where

import qualified Numeric.Natural as Natural

-- | CR 706.8a: a die result stored on a permanent: the kind of die rolled, by
-- its sides (CR 706.1a), and the result.
data StoredResult = MkStoredResult
  { sides :: Natural.Natural,
    value :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
