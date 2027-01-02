{-# LANGUAGE Safe #-}

module Parun.Types.StatedEffect where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 611.2: one stored effect as a player choosing among them is shown it,
-- and what tells it apart from the others: never what it does.
data StatedEffect = MkStatedEffect
  { source :: ObjectId.ObjectId,
    -- | CR 613.7: when it began; Nothing for a row that keeps no timestamp.
    began :: Maybe Timestamp.Timestamp,
    -- | The resolution that made it, where a row without a timestamp says.
    resolution :: Maybe ObjectId.ObjectId,
    -- | CR 611.2c: the objects it names; none for one over a class of them.
    objects :: Set.Set ObjectId.ObjectId,
    -- | The players it names.
    players :: Set.Set PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)

-- | An effect naming nothing, whose row keeps no timestamp.
of_ :: ObjectId.ObjectId -> StatedEffect
of_ oid =
  MkStatedEffect
    { source = oid,
      began = Nothing,
      resolution = Nothing,
      objects = Set.empty,
      players = Set.empty
    }
