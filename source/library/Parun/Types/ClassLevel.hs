{-# LANGUAGE Safe #-}

module Parun.Types.ClassLevel where

import qualified Numeric.Natural as Natural

-- | CR 717.2b: the level designation a permanent has. NOT a counter: CR 717.4
-- says a leveler's level counters (Parun.Types.CounterKind's Level arm) do
-- not interact with it, so they may not share a field.
--
-- CR 717.2d's "treated as though its level is 1" is `defaulted` below rather
-- than an initial value, so Object.classLevel stays a Maybe and "has no level"
-- keeps its own representation.
newtype ClassLevel = MkClassLevel
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | CR 717.2d's reader: the level of a permanent that may not have one.
defaulted :: Maybe ClassLevel -> Natural.Natural
defaulted = maybe 1 unwrap
