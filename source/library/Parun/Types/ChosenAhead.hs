{-# LANGUAGE Safe #-}

module Parun.Types.ChosenAhead where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.Response as Response

-- | CR 101.4: what a player who did not pay a CR 118.12 offer chose, with that
-- answer, for what follows from it.
data ChosenAhead = MkChosenAhead
  { -- | The answers they gave, for the consequence to be performed from
    -- (Parun.Engine.Replay.replaying).
    answers :: [Response.Response],
    -- | The objects a later player knows they chose (CR 101.4b).
    picked :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
