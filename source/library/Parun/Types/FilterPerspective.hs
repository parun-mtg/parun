{-# LANGUAGE Safe #-}

module Parun.Types.FilterPerspective where

import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.SlotName as SlotName

-- | CR 109.5: whose "you" a Parun.Types.Filter's FromPerspective nest is read with.
data FilterPerspective
  = -- | The one player the slot names, for a player candidate.
    OfBound SlotName.SlotName
  | -- | CR 108.3 / 108.4: this player of the candidate object's.
    OfHolder Holder.Holder
  deriving (Eq, Ord, Show)
