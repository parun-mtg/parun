{-# LANGUAGE Safe #-}

module Parun.Types.Prohibit where

import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Prohibition as Prohibition
import qualified Parun.Types.RestrictedCreatures as RestrictedCreatures

-- | The payload of Parun.Types.Effect's Prohibit arm: CR 101.2's "can't",
-- standing over the objects 'affected' describes for 'duration' (CR 611.2a). It
-- outlives its source, where a printed carrier
-- (Parun.Types.ActivationProhibition and its siblings) is gathered live off
-- one.
--
-- "They can't phase in" is written BEFORE its PhaseOut (Teferi, Timeless
-- Voyager): a Named ref reads the battlefield, which they have left once that
-- has resolved.
data Prohibit = MkProhibit
  { what :: Prohibition.Prohibition,
    duration :: Duration.Duration,
    -- | Named for what a ref picks at resolution; Matching for a class re-read at each asking.
    affected :: RestrictedCreatures.RestrictedCreatures ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
