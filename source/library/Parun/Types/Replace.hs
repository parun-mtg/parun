{-# LANGUAGE Safe #-}

module Parun.Types.Replace where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.Uses as Uses

-- | CR 614: install a floating replacement effect -- how long it lasts, how many
-- times it applies, what it attaches to, what gates its creation, and what it
-- actually rewrites.
--
-- Parametric in the EFFECT for Parun.Types.DamageR's reason, and in the ABILITY
-- for Parun.Types.ReplacementEffect's, instantiated at `Effect card ability` and
-- `ability` where Parun.Types.Effect declares the arm that holds it.
data Replace card ability effect = MkReplace
  { duration :: Duration.Duration,
    uses :: Uses.Uses,
    origin :: ReplacementOrigin.ReplacementOrigin,
    -- | The clause's printed "if". Nothing is the unconditional case.
    --
    -- Not a gate on installation: CR 614.1 asks a replacement effect's
    -- applicability as the event would happen, so Resolve copies this onto
    -- Parun.Types.ActiveReplacement.condition and the CR 616.1 loop asks it
    -- there. A row with a stated duration can tell the two apart (Synthetic
    -- Voltaic Surge). Asked against the same board as
    -- Parun.Types.PrintedReplacement.condition; see that field for which one.
    condition :: Maybe Condition.Condition,
    effect :: ReplacementEffect.ReplacementEffect card ability effect
  }
  deriving (Eq, Ord, Show)
