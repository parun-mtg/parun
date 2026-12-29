{-# LANGUAGE Safe #-}

module Parun.Types.ClassLevelChange where

import qualified Parun.Types.ClassLevel as ClassLevel
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 717.2a: a permanent's class level BECAME something, with the level before
-- and the level after.

-- The pair rather than the new level alone: "when this Class becomes level N"
-- asks for a THRESHOLD CROSSING, and a Class at level 3 set to 3 again crossed
-- nothing.
--
-- `before` is the DEFAULTED level, since CR 717.2d reads a permanent with no
-- level as level 1. Object.classLevel keeps the Maybe.
data ClassLevelChange = MkClassLevelChange
  { object :: ObjectId.ObjectId,
    before :: ClassLevel.ClassLevel,
    after :: ClassLevel.ClassLevel
  }
  deriving (Eq, Ord, Show)
