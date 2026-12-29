{-# LANGUAGE Safe #-}

module Parun.Types.DamageR where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageRewrite as DamageRewrite

-- | The payload of Parun.Types.ReplacementEffect's DamageR arm: which damage
-- events are intercepted, how each is rewritten, and CR 615.5's additional
-- effect riding the prevention.
--
-- Parametric in the EFFECT to stay out of a module cycle: Parun.Types.Effect's
-- Replace arm holds a Parun.Types.ReplacementEffect, which holds this.
data DamageR effect = MkDamageR
  { matching :: DamagePattern.DamagePattern,
    rewrite :: DamageRewrite.DamageRewrite effect,
    -- | CR 615.5's additional effect (Stormwild Capridor). Unlike
    -- Parun.Types.ActiveReplacement.rider it needs no snapshot: the source is
    -- on the battlefield, so Parun.Engine.Replacement.collect supplies the
    -- environment live.
    --
    -- Meaningful only beside a preventing `rewrite`; Parun.CardSpec's
    -- riderWithoutPreventionOffends holds card data to that.
    riders :: Seq.Seq effect,
    -- | CR 615.1a's "you MAY prevent" (Battletide Alchemist) or CR 614.9's "you
    -- may have that damage dealt to you instead" (Blood of the Martyr): the
    -- row's controller is asked as it applies, unless CR 614.9 makes the
    -- redirection do nothing, and declining leaves the event standing.
    -- Elided when False, `riders`' posture.
    optional :: Bool,
    -- | Whether the text says "if a source [or a creature] would deal damage"
    -- (Nine Lives) rather than "if damage would be dealt" (Phantom Wurm): then
    -- `riders`, or a RunEffects rewrite's effects, run once for each source of
    -- one simultaneous batch
    -- (docs/decisions/how-many-times-a-preventions-additional-effect-runs.md).
    -- Such a row is also a choice for each source beside another
    -- (Parun.Engine.Replacement.sweeps), riders or none.
    eachSource :: Bool
  }
  deriving (Eq, Ord, Show)
