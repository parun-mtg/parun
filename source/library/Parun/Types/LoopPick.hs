{-# LANGUAGE Safe #-}

module Parun.Types.LoopPick where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 101.4b: what one player picked inside a Parun.Types.ForEach loop, for
-- Parun.Types.Scratch's loopPicks.
data LoopPick = MkLoopPick
  { chooser :: PlayerId.PlayerId,
    picked :: Set.Set ObjectId.ObjectId,
    -- | Whether the pick is hidden from the other players until the loop ends
    -- (Parun.Types.ChoosePermanents' secret).
    secret :: Bool
  }
  deriving (Eq, Ord, Show)
