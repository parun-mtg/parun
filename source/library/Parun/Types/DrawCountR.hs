{-# LANGUAGE Safe #-}

module Parun.Types.DrawCountR where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DrawCountRewrite as DrawCountRewrite

-- | The payload of Parun.Types.ReplacementEffect's DrawCountR arm: whose draw
-- INSTRUCTIONS the row watches (CR 121.2a), how many cards one has to name
-- before the row applies, and what happens instead.
data DrawCountR = MkDrawCountR
  { whose :: ControllerRelation.ControllerRelation,
    -- | CR 614.1a: the fewest cards an instruction must name for the row to apply at all.
    atLeast :: Natural.Natural,
    rewrite :: DrawCountRewrite.DrawCountRewrite
  }
  deriving (Eq, Ord, Show)
