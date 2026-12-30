{-# LANGUAGE Safe #-}

module Parun.Types.Saddling where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 702.171c's "saddles" relation for one saddle activation.
data Saddling = MkSaddling
  { mount :: ObjectId.ObjectId,
    -- | CR 702.171c: the creatures tapped to pay the cost of THAT saddle ability.
    saddledBy :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
