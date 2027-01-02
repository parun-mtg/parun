{-# LANGUAGE Safe #-}

module Parun.Types.BecameUntapped where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.26b: one permanent became untapped, and the player who untapped it:
-- docs/decisions/who-untaps-a-permanent.md.
data BecameUntapped = MkBecameUntapped
  { permanent :: ObjectId.ObjectId,
    untapper :: PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
