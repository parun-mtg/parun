{-# LANGUAGE Safe #-}

module Parun.Types.PhaseRewrite where

import qualified Data.Sequence as Seq

-- | CR 614.10 / 614.1b: what a skip does with the step, phase or turn it
-- intercepts. The effects run as the next one to actually occur begins
-- (CR 614.10b), where a skipped draw's (Parun.Types.DrawRewrite) run at once.
data PhaseRewrite effect
  = -- | CR 614.1b: replaced with nothing.
    Skip
  | -- | CR 614.10b: may be skipped for these effects, queued on GameState.pendingSkipEffects.
    MaySkipFor (Seq.Seq effect)
  deriving (Eq, Ord, Show)
