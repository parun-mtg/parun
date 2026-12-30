{-# LANGUAGE Safe #-}

module Parun.Types.MoveCardsFromGraveyard where

import qualified Parun.Types.CostDestination as CostDestination
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ObjectCount as ObjectCount
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Trait as Trait

-- | This many matching cards from the named players' graveyards, exiled
-- (CR 406.2) or put elsewhere. "Any number" is the announced count (CR 601.2b),
-- and ObjectCount.Every picks nothing.
data MoveCardsFromGraveyard keyword = MkMoveCardsFromGraveyard
  { count :: ObjectCount.ObjectCount,
    whichCards :: Filter.Filter keyword,
    destination :: CostDestination.CostDestination,
    -- | CR 400.3 / 109.5: whose graveyards the cards come from, against the payer.
    players :: PlayerScope.PlayerScope,
    -- | What the cards must hold in common, if anything; one graveyard is Trait.Owner (CR 400.3).
    sharing :: Maybe Trait.Trait
  }
  deriving (Eq, Ord, Show)
