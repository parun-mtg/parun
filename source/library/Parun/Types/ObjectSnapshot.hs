{-# LANGUAGE Safe #-}

module Parun.Types.ObjectSnapshot where

import qualified Data.Set as Set
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Zone as Zone

-- | CR 608.2i: one object as it stood at a recorded moment, for a later Filter.
-- Ids are never reused, so Filter.IsSource asks about the same incarnation
-- (CR 400.7).
data ObjectSnapshot = MkObjectSnapshot
  { object :: ObjectId.ObjectId,
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 108.4: Nothing for a card in a zone that gives it no controller.
    controller :: Maybe PlayerId.PlayerId,
    owner :: PlayerId.PlayerId,
    -- | CR 400.1: the zone it was in, which CR 109.2's "a creature" asks.
    zone :: Zone.Zone,
    -- | CR 113.6 / 113.6p: where its abilities that state no zone functioned.
    home :: Zone.Zone,
    -- | CR 611.3a: its granted abilities' unmet "as long as" clauses, still in `characteristics`.
    lapsedGrants :: Set.Set Condition.Condition
  }
  deriving (Eq, Ord, Show)
