{-# LANGUAGE Safe #-}

module Parun.Types.Convoking where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 702.51c's "convoked" relation for one cast: the spell, and the creatures
-- tapped to pay for mana in its total cost that way.
data Convoking = MkConvoking
  { spell :: ObjectId.ObjectId,
    -- | CR 702.51a: the creatures tapped rather than paying mana; never empty.
    convokedBy :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
