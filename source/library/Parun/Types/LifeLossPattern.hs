{-# LANGUAGE Safe #-}

module Parun.Types.LifeLossPattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.LifeLossCause as LifeLossCause

-- | CR 614.1a: which life losses a life-total replacement intercepts -- WHOSE
-- life total, and what CAUSED the loss.
--
-- No field is about HOW MUCH life would be lost: Worship's threshold is on the
-- RESULTING TOTAL (Parun.Types.LifeLossRewrite), and Ashiok, Wicked
-- Manipulator's on the amount against a zone count
-- (Parun.Engine.Replacement.breaches).
data LifeLossPattern = MkLifeLossPattern
  { -- | CR 109.5's relation, read against the candidate's "you", of the players
    -- Parun.Engine.Replacement.lossSubjects names.
    whose :: ControllerRelation.ControllerRelation,
    -- | Our own encoding convention, not a rule: Nothing means any cause, never
    -- no cause.
    whichCause :: Maybe LifeLossCause.LifeLossCause
  }
  deriving (Eq, Ord, Show)
