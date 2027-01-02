{-# LANGUAGE Safe #-}

module Parun.Types.Combine where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | Augment's "combine it with target host": a card becomes part of a permanent.
data Combine = MkCombine
  { -- | The card with augment, in whatever zone off the battlefield it lies.
    card :: ObjectRef.ObjectRef,
    -- | The host permanent it joins.
    host :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
