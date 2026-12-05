{-# LANGUAGE Safe #-}

module Parun.Types.EntryPrice where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ExiledToGraveyard as ExiledToGraveyard
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | What CR 614.1c's "as this enters, you may [price]. If you don't, it enters
-- tapped" asks for, or "if you do" buys -- the payload of
-- Parun.Types.EntryRewrite's OrTapped arm.
data EntryPrice
  = -- | CR 119.4: pay N life (Razorgrass Field).
    PayLife Natural.Natural
  | -- | CR 701.20a: reveal a matching card from your hand (Rustic Clachan).
    Reveal (Filter.Filter Keyword.Keyword)
  | -- | CR 701.4a: behold a matching object (Theorist's Sanctum).
    Behold (Filter.Filter Keyword.Keyword)
  | -- | CR 614.13a: return a matching permanent you control to its owner's hand
    -- (Rescuer Sphinx).
    ReturnToHand (Filter.Filter Keyword.Keyword)
  | -- | CR 406.4: put matching cards from exile into their owners' graveyards
    -- (Ulamog's Despoiler).
    PutExiledIntoGraveyard ExiledToGraveyard.ExiledToGraveyard
  deriving (Eq, Ord, Show)
