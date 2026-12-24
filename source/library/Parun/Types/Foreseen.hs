{-# LANGUAGE Safe #-}

module Parun.Types.Foreseen where

import qualified Parun.Types.BindObjects as BindObjects
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef

-- | What an instruction means to what its spell would destroy if it resolved
-- now (CR 701.8a): Parun.Engine.Resolve.Slots.foreseen's answer.
data Foreseen ability
  = -- | It destroys these (CR 701.8a).
    Destroys ObjectRef.ObjectRef
  | -- | It modifies what a later one destroys (CR 611.2c).
    Modifies (ModifyTarget.ModifyTarget ability)
  | -- | It names what a later one destroys (CR 608.2c).
    Names BindObjects.BindObjects
  deriving (Eq, Ord, Show)
