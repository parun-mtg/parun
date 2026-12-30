{-# LANGUAGE Safe #-}

module Parun.Types.Selection where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.DifferingValue as DifferingValue
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Threshold as Threshold

-- | What the objects one selection of a Parun.Types.Claim takes must be
-- TOGETHER, where not every group of them serves it: the claim then contends
-- for which objects, not how many.
data Selection
  = -- | Their amounts reach a total (CR 702.122a, 701.59a).
    Reaching Threshold.Threshold
  | -- | This many, no two sharing a DifferentIn value (CR 201.2b); the map is each pool object's.
    KeptApart Natural.Natural (Map.Map ObjectId.ObjectId (Set.Set (DifferentIn.DifferentIn, DifferingValue.DifferingValue)))
  | -- | This many, all holding one Trait value (CR 205.3m, 201.2a); the map is each pool object's.
    SharingOne Natural.Natural (Map.Map ObjectId.ObjectId (Set.Set DifferingValue.DifferingValue))
  | -- | Any number, holding this many card types among them (CR 205.2a); the map is each object's.
    Covering Natural.Natural (Map.Map ObjectId.ObjectId (Set.Set CardType.CardType))
  deriving (Eq, Ord, Show)
