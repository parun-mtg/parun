{-# LANGUAGE Safe #-}

module Parun.Types.Mentored where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 702.134a's mentor: which creature mentored, and which it mentored.
data Mentored = MkMentored
  { mentor :: ObjectId.ObjectId,
    mentored :: ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
