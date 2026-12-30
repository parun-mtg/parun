{-# LANGUAGE Safe #-}

module Parun.Types.DamageR where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageRewrite as DamageRewrite

-- | Which damage events are intercepted, how each is rewritten, and CR 615.5's
-- additional effect riding the prevention.
data DamageR effect = MkDamageR
  { matching :: DamagePattern.DamagePattern,
    rewrite :: DamageRewrite.DamageRewrite effect,
    -- | CR 615.5's additional effect, its environment read live off the source.
    --
    -- Meaningful only beside a preventing `rewrite` (Parun.EffectLintSpec's
    -- riderWithoutPreventionOffends).
    riders :: Seq.Seq effect,
    -- | CR 615.1a's "you MAY prevent", or CR 614.9's "you may have": the controller is asked.
    optional :: Bool,
    -- | Whether the text says "if a source would deal damage", so `riders` run once per source.
    --
    -- So do a RunEffects rewrite's effects
    -- (docs/decisions/how-many-times-a-preventions-additional-effect-runs.md).
    -- Such a row is also a choice for each source beside another
    -- (Parun.Engine.Replacement.sweeps).
    eachSource :: Bool
  }
  deriving (Eq, Ord, Show)
