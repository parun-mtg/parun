{-# LANGUAGE Safe #-}

module Parun.Types.TappedForKeyword where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.TapKeyword as TapKeyword

-- | CR 702.122b / 702.171c / 702.184a: one creature tapped to pay the cost of
-- a permanent's crew, saddle or station ability.
data TappedForKeyword = MkTappedForKeyword
  { keyword :: TapKeyword.TapKeyword,
    -- | The Vehicle, the Mount or the permanent stationed.
    permanent :: ObjectId.ObjectId,
    creature :: ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
