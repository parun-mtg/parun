{-# LANGUAGE Safe #-}

module Parun.Types.Combine where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Zone as Zone

-- | Augment's "combine it with target host": a card becomes part of a permanent.
data Combine = MkCombine
  { -- | The card with augment, in whatever zone off the battlefield it lies.
    card :: ObjectRef.ObjectRef,
    -- | The host permanent it joins.
    host :: ObjectRef.ObjectRef,
    -- | CR 113.6m: the zone the text says it joins from, where this says so itself (Zombified).
    origin :: Maybe Zone.Zone
  }
  deriving (Eq, Ord, Show)
