{-# LANGUAGE Safe #-}

module Parun.Types.Drew where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 121.1: a player drew a card, and which draw of the turn it was.
data Drew = MkDrew
  { player :: PlayerId.PlayerId,
    nth :: Natural.Natural,
    -- | CR 504.1: the drawer's own turn-based draw, the first one drawn in
    -- their draw step
    -- (docs/decisions/which-draw-is-the-first-one-drawn-in-a-draw-step.md).
    turnBased :: Bool,
    -- | The card, as the object it became in the hand (CR 400.7).
    card :: ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
