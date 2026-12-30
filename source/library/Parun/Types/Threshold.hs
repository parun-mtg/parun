{-# LANGUAGE Safe #-}

module Parun.Types.Threshold where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 702.122a / CR 701.59a: a total the objects one selection takes must
-- reach between them, so a Parun.Types.Claim carrying one contends for which
-- objects, not how many.
data Threshold = MkThreshold
  { -- | The N a selection's amounts must reach.
    total :: Integer,
    -- | What each object in the claim's pool adds towards it.
    amounts :: Map.Map ObjectId.ObjectId Integer
  }
  deriving (Eq, Ord, Show)
