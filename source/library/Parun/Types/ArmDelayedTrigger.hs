{-# LANGUAGE Safe #-}

module Parun.Types.ArmDelayedTrigger where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Onset as Onset
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 603.7: which delayed triggered ability to arm, and the temporal envelope
-- to arm it inside -- when it becomes armed, and how long it stays armed.
--
-- Parametric in `ability`, a whole ability, because Effect names this record.
data ArmDelayedTrigger ability = MkArmDelayedTrigger
  { name :: AbilityName.AbilityName,
    -- | CR 603.7a: when it becomes armed, nearly always Immediately.
    onset :: Onset.Onset,
    -- | CR 603.7b's stated duration; Nothing is once only, at the next trigger event.
    duration :: Maybe Duration.Duration,
    -- | CR 603.7a / 613.1f: its own text; Nothing where the source's own card declares `name`.
    --
    -- Carried inside a quoted ability, so that it travels with every grant and
    -- copy of the quotation.
    ability :: Maybe ability,
    -- | The player of a one-time boon, who controls it in place of CR 603.7d-e's, if it is one.
    boon :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
