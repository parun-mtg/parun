{-# LANGUAGE Safe #-}

module Parun.Types.Result where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.TeamId as TeamId

data Result
  = -- | CR 104.2: these players won, in seating order; several only by one effect (CR 104.2b).
    Won (NonEmpty.NonEmpty PlayerId.PlayerId)
  | -- | CR 104.2c: a team won, and each player on it wins, one who had already lost included.
    TeamWon TeamId.TeamId
  | Drawn
  deriving (Eq, Ord, Show)
