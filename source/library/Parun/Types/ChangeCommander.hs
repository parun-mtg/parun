{-# LANGUAGE Safe #-}

module Parun.Types.ChangeCommander where

import qualified Parun.Types.CommanderChange as CommanderChange
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 903.3: what becomes of the commander designation of each card
-- representing the objects.
data ChangeCommander = MkChangeCommander
  { objects :: ObjectRef.ObjectRef,
    change :: CommanderChange.CommanderChange
  }
  deriving (Eq, Ord, Show)
