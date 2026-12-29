{-# LANGUAGE Safe #-}

module Parun.Types.TargetCount where

import qualified Numeric.Natural as Natural

-- | CR 601.2c: how many targets one instance of the word "target" takes,
-- `least` through `most`. "Target creature" is 1 to 1, CR 115.6's "up to one
-- target creature" 0 to 1, and "any number of target creatures" 0 to no
-- maximum.
--
-- `most` is a Maybe because "any number" names no maximum. The board is then
-- the only ceiling, so every reader of `most` asks `ceilingOn` with the
-- candidate count rather than reading the field.
--
-- `least <= most` and `1 <= most` are invariants nothing in this module
-- maintains: Parun.Codec.TargetCount rejects a range that breaks either. An
-- impossible range makes a mode unfillable rather than making anything crash.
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

-- CR 601.2c: the most targets this count can be announced with on a board
-- offering `candidates` legal recipients -- the printed maximum where the card
-- states one, and the candidates themselves where it says "any number".
ceilingOn :: Natural.Natural -> TargetCount -> Natural.Natural
ceilingOn candidates = maybe candidates (min candidates) . most

-- May this count be answered with more than one target? True for "any number",
-- which states no maximum to compare against.
plural :: TargetCount -> Bool
plural = maybe True (> 1) . most
