{-# LANGUAGE Safe #-}

module Parun.Types.VisitRoll where

import qualified Data.Set as Set
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.52a: a roll to visit Attractions, and those it visited.
data VisitRoll = MkVisitRoll
  { rolled :: DieResult.DieResult PlayerId.PlayerId,
    visited :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
