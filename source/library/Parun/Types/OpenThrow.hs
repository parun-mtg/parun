{-# LANGUAGE Safe #-}

module Parun.Types.OpenThrow where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 706.2b / 705.1: one die or coin while an ability activated over it may throw it again.
data OpenThrow = MkOpenThrow
  { -- | The Die creature whose reroll this is; Nothing for any other throw.
    die :: Maybe ObjectId.ObjectId,
    -- | Who is to throw it again, in the order their abilities asked.
    askedBy :: [PlayerId.PlayerId]
  }
  deriving (Eq, Ord, Show)
