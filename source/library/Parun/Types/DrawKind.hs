{-# LANGUAGE Safe #-}

module Parun.Types.DrawKind where

import qualified Parun.Types.PlayerId as PlayerId

-- | CR 121.1: which draw a proposed draw is.
data DrawKind
  = -- | CR 504.1: this player's turn-based draw, still so if CR 614.10 has another player draw.
    --
    -- The one draw Chains of Mephistopheles exempts (its ruling, 2007-09-16).
    TurnBased PlayerId.PlayerId
  | -- | CR 103.5: a draw for an opening hand, a mulligan's included, which no
    -- draw prohibition reaches
    -- (docs/decisions/whether-a-vanguards-draw-prohibition-reaches-the-opening-hand.md).
    OpeningHand
  | -- | CR 121.1: any other draw, a replacement's new draws included.
    Other
  deriving (Eq, Ord, Show)
