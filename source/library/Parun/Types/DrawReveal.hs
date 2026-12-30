{-# LANGUAGE Safe #-}

module Parun.Types.DrawReveal where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.RevealObligation as RevealObligation

-- | CR 603.11 / 121.9: a draw-time reveal's static half: whether it instructs
-- or allows the reveal, and which draw of the turn it reveals. No ordinal is
-- every draw.
data DrawReveal = MkDrawReveal
  { obligation :: RevealObligation.RevealObligation,
    nth :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
