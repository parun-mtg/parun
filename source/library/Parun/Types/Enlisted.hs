{-# LANGUAGE Safe #-}

module Parun.Types.Enlisted where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 702.154c's "enlists": which creature enlisted, and which it tapped.

-- Both fields are an ObjectId: a swap would compile and credit the wrong
-- creature.
data Enlisted = MkEnlisted
  { enlister :: ObjectId.ObjectId,
    enlisted :: ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
