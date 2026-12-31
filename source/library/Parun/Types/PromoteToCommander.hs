{-# LANGUAGE Safe #-}

module Parun.Types.PromoteToCommander where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 903.3: each card representing the objects becomes a commander of that
-- object's owner.
data PromoteToCommander = MkPromoteToCommander
  { objects :: ObjectRef.ObjectRef,
    -- | Whether that owner's other commanders are commanders no longer.
    only :: Bool
  }
  deriving (Eq, Ord, Show)
