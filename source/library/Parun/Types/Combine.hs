{-# LANGUAGE Safe #-}

module Parun.Types.Combine where

import qualified Parun.Types.CombineAs as CombineAs
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Zone as Zone

-- | A card becomes part of a permanent: augment's "combine it with target host", or a back face.
data Combine = MkCombine
  { -- | The card, in whatever zone off the battlefield it lies.
    card :: ObjectRef.ObjectRef,
    -- | The permanent it joins.
    host :: ObjectRef.ObjectRef,
    -- | CR 113.6m: the zone the text says it joins from, where this says so itself (Zombified).
    origin :: Maybe Zone.Zone,
    -- | Which part of the permanent it becomes.
    as :: CombineAs.CombineAs
  }
  deriving (Eq, Ord, Show)
