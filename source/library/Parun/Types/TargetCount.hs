{-# LANGUAGE Safe #-}

module Parun.Types.TargetCount where

import qualified Numeric.Natural as Natural

-- | CR 601.2c: how many targets one instance of the word "target" takes,
-- `least` through `most`. Nothing is "any number", so read `most` through
-- `ceilingOn`.
--
-- `least <= most` and `1 <= most` are not maintained here:
-- Parun.Codec.TargetCount rejects a range that breaks either.
data TargetCount = MkTargetCount
  { least :: Natural.Natural,
    most :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- The ordinary "target creature": exactly one, and no announcement.
one :: TargetCount
one = MkTargetCount {least = 1, most = Just 1}

-- CR 115.6's "up to N target creatures": zero through N.
upTo :: Natural.Natural -> TargetCount
upTo n = MkTargetCount {least = 0, most = Just n}

-- CR 601.2c's "any number of target ...": zero through whatever the board offers.
anyNumber :: TargetCount
anyNumber = MkTargetCount {least = 0, most = Nothing}

-- CR 601.2c: the most targets this count can be announced with, out of
-- `candidates` legal recipients.
ceilingOn :: Natural.Natural -> TargetCount -> Natural.Natural
ceilingOn candidates = maybe candidates (min candidates) . most

-- May this count be answered with more than one target? True for "any number".
plural :: TargetCount -> Bool
plural = maybe True (> 1) . most
