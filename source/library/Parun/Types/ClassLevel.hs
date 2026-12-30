{-# LANGUAGE Safe #-}

module Parun.Types.ClassLevel where

import qualified Numeric.Natural as Natural

-- | CR 717.2b: the level designation a permanent has, which is no level counter
-- (CR 717.4). Object.classLevel stays a Maybe, read through `defaulted`
-- (CR 717.2d).
newtype ClassLevel = MkClassLevel
  { unwrap :: Natural.Natural
  }
  deriving (Eq, Ord, Show)

-- | CR 717.2d's reader: the level of a permanent that may not have one.
defaulted :: Maybe ClassLevel -> Natural.Natural
defaulted = maybe 1 unwrap
