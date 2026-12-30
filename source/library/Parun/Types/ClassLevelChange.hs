{-# LANGUAGE Safe #-}

module Parun.Types.ClassLevelChange where

import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 717.2a: a permanent's class level BECAME something, with the level before
-- and the level after.

-- Both levels, since "when this Class becomes level N" asks for a threshold
-- crossing. `before` is the defaulted level (CR 717.2d).
data ClassLevelChange = MkClassLevelChange
  { object :: ObjectId.ObjectId,
    before :: ClassLevel.ClassLevel,
    after :: ClassLevel.ClassLevel
  }
  deriving (Eq, Ord, Show)
