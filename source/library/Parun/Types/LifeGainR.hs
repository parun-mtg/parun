{-# LANGUAGE Safe #-}

module Parun.Types.LifeGainR where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.LifeGainCause as LifeGainCause
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite

-- | CR 119.10 / 614.1a: whose life gains are intercepted, what caused them, and
-- what happens instead.
data LifeGainR = MkLifeGainR
  { whose :: ControllerRelation.ControllerRelation,
    -- | CR 609.1: the cause the gain must have.
    whichCause :: LifeGainCause.LifeGainCause,
    rewrite :: LifeGainRewrite.LifeGainRewrite
  }
  deriving (Eq, Ord, Show)
