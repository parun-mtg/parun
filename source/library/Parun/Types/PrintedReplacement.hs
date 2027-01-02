{-# LANGUAGE Safe #-}

module Parun.Types.PrintedReplacement where

import qualified Data.Set as Set
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.Zone as Zone

-- | CR 604.2: one replacement effect a permanent's static ability creates, plus
-- the "as long as" clause gating it. Parun.Types.Face lists these; the floating
-- twin a resolution installs is Parun.Types.Replace, and the one the CR 616.1
-- loop carries is Parun.Types.ActiveReplacement.
data PrintedReplacement card ability effect = MkPrintedReplacement
  { -- | CR 611.3a: the ability's "as long as" clause; Nothing leaves CR 604.2's functioning.
    --
    -- Asked when the event would happen, never latched (CR 604.1), against
    -- Parun.Engine.Projection.boardAsEntering: the live board minus every
    -- permanent that is materialized but not entered while an entry loop runs
    -- (CR 614.12a).
    --
    -- CR 109.5's "you" is read live here; Parun.Types.Replace's row bakes the
    -- controller.
    condition :: Maybe Condition.Condition,
    effect :: ReplacementEffect.ReplacementEffect card ability effect,
    -- | CR 113.6b: the zones this row STATES its ability functions in, empty if it states none.
    --
    -- Not a Condition: CR 113.6 decides which zone's walk gathers a row at all,
    -- so a condition could narrow a gather but never widen one. Empty leaves
    -- CR 113.6's own defaults standing (CR 113.6p, 114.4), and a stated set
    -- REPLACES them.
    functionsFrom :: Set.Set Zone.Zone,
    -- | The name the SAME card's other clauses call this ability (CR 613.1f); a triggered ability's too where the two are one (CR 113.2c).
    name :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)
