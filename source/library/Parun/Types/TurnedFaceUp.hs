{-# LANGUAGE Safe #-}

module Parun.Types.TurnedFaceUp where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 708.7: a face-down permanent was turned face up, by special action or as
-- an effect's controller, with the X chosen for the cost that turned it
-- (CR 107.3d): Nothing where no cost had an X, and Just 0 where the player
-- chose zero.
data TurnedFaceUp = MkTurnedFaceUp
  { object :: ObjectId.ObjectId,
    player :: PlayerId.PlayerId,
    announcedX :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
