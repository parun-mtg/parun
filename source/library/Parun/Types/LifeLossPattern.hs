{-# LANGUAGE Safe #-}

module Parun.Types.LifeLossPattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.LifeLossCause as LifeLossCause

-- | CR 614.1a: which life losses a life-total replacement intercepts, by whose
-- life total and by cause. How much is lost is judged in
-- Parun.Engine.Replacement.breaches.
data LifeLossPattern = MkLifeLossPattern
  { -- | CR 109.5: whose, against the candidate's "you" (Parun.Engine.Replacement.lossSubjects).
    whose :: ControllerRelation.ControllerRelation,
    -- | Nothing means any cause.
    whichCause :: Maybe LifeLossCause.LifeLossCause
  }
  deriving (Eq, Ord, Show)
