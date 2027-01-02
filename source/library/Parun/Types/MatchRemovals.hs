{-# LANGUAGE Safe #-}

module Parun.Types.MatchRemovals where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 100.6a: what effects have removed from the match, which its later games
-- are played without.
data MatchRemovals = MkMatchRemovals
  { -- | The names banned: every card with one is gone from every deck and sideboard.
    banned :: Set.Set CardName.CardName,
    -- | CR 400.11a: how many of each card were taken out of each player's sideboard.
    sideboards :: Map.Map PlayerId.PlayerId (Map.Map PrintingId.PrintingId Natural.Natural)
  }
  deriving (Eq, Ord, Show)

none :: MatchRemovals
none = MkMatchRemovals Set.empty Map.empty
