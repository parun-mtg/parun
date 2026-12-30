{-# LANGUAGE Safe #-}

module Parun.Types.PermanentWasSacrificed where

import qualified Parun.Types.CastUnderWay as CastUnderWay
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SacrificeCause as SacrificeCause

-- | CR 701.21a: a permanent was sacrificed, by whom, and the casts under way as it was.

-- `cause` says whether CR 702.82b calls it devoured.
data PermanentWasSacrificed = MkPermanentWasSacrificed
  { player :: PlayerId.PlayerId,
    permanent :: ObjectId.ObjectId,
    cause :: SacrificeCause.SacrificeCause,
    -- | CR 601.2: the spells being cast as it was sacrificed (Scratch.casting), innermost first.
    whileCasting :: [CastUnderWay.CastUnderWay]
  }
  deriving (Eq, Ord, Show)
