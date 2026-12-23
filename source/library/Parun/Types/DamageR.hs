{-# LANGUAGE Safe #-}

module Parun.Types.DamageR where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamagePattern as DamagePattern
import qualified Parun.Types.DamageRewrite as DamageRewrite

-- | The payload of Parun.Types.ReplacementEffect's DamageR arm (#1305): which
-- damage events are intercepted, how each is rewritten, and CR 615.5's
-- additional effect riding the prevention.
--
-- Parametric in the EFFECT rather than in the card, which is what keeps this out
-- of a module cycle: Parun.Types.Effect's Replace arm holds a
-- Parun.Types.ReplacementEffect, which holds this, so naming Effect here would
-- need an hs-boot file. Parun.Types.PreventNextDamage is the same trick for the
-- same reason, and the parameter is instantiated at `Effect card` where
-- Parun.Types.Face declares the field.
data DamageR effect = MkDamageR
  { matching :: DamagePattern.DamagePattern,
    rewrite :: DamageRewrite.DamageRewrite effect,
    -- | CR 615.5's additional effect -- Stormwild Capridor's "put a +1/+1
    -- counter on this creature for each 1 damage prevented this way". Empty for
    -- every other replacement in the pool, so the key is elided rather than
    -- written as an empty array.
    --
    -- Here rather than on a floating row's carrier because THIS is the one a
    -- card writes: Parun.Types.ActiveReplacement.rider carries the shield either
    -- prevention opcode installed, whose targets and CR 109.5 "you" had
    -- to be snapshotted at resolution (see Parun.Types.PreventionRider). A
    -- permanent's static ability snapshots neither -- its source is on the
    -- battlefield to be asked -- so it needs only the program, and
    -- Parun.Engine.Replacement.collect supplies the environment live.
    --
    -- Meaningful only beside a preventing `rewrite`, since CR 615.5 is about
    -- prevention effects; Parun.CardSpec's riderWithoutPreventionOffends is what
    -- holds card data to that, the type being unable to.
    riders :: Seq.Seq effect,
    -- | CR 615.1a's "you MAY prevent" (Battletide Alchemist) or CR 614.9's "you
    -- may have that damage dealt to you instead" (Blood of the Martyr): the
    -- row's controller is asked as it applies, unless CR 614.9 makes the
    -- redirection do nothing, and declining leaves the event standing.
    -- Elided when False, `riders`' posture.
    optional :: Bool,
    -- | Whether the text says "if a source [or a creature] would deal damage"
    -- (Nine Lives) rather than "if damage would be dealt" (Phantom Wurm): then
    -- `riders`, or a RunEffects rewrite's effects (Soul-Scar Mage), run once for
    -- each source of one simultaneous batch, not once
    -- (docs/decisions/how-many-times-a-preventions-additional-effect-runs.md).
    -- Such a row is also a choice for each source beside another
    -- (Parun.Engine.Replacement.sweeps), riders or none.
    -- Elided when False, `riders`' posture.
    eachSource :: Bool
  }
  deriving (Eq, Ord, Show)
