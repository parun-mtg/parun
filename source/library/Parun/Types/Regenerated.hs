{-# LANGUAGE Safe #-}

module Parun.Types.Regenerated where

import qualified Parun.Types.ObjectId as ObjectId

-- | CR 701.19a / 701.19b: a regeneration replaced a permanent's destruction,
-- with what "when it regenerates this way" (CR 603.7) compares against.
data Regenerated = MkRegenerated
  { permanent :: ObjectId.ObjectId,
    -- | The resolving object that made the shield; Nothing for a static ability's (CR 701.19b).
    resolution :: Maybe ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
