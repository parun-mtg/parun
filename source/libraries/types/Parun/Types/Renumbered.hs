{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.Renumbered where

import qualified Data.Data as Data
import qualified Numeric.Natural as Natural

-- | CR 733.3: a value as loop detection compares it, built by
-- Parun.Engine.Fragmented.renumbered from its Data.Data structure: each
-- constructor by its index, each primitive by its value, and each object id and
-- timestamp by its rank among those the compared state holds (CR 400.7, 613.7).
data Renumbered
  = -- | An algebraic constructor, by its index in its type, with its fields.
    Constructed Int [Renumbered]
  | -- | An integral primitive.
    Integral Integer
  | -- | A fractional primitive.
    Fractional Rational
  | -- | A character.
    Character Char
  | -- | An object id or timestamp, by its rank among those the state holds.
    Ranked Int
  | -- | An object id or timestamp the state does not hold, as it stands.
    Unranked Natural.Natural
  deriving (Data.Data, Eq, Ord, Show)
