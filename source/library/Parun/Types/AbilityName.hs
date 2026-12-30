{-# LANGUAGE Safe #-}

module Parun.Types.AbilityName where

import qualified Data.Text as Text

-- | The name a card gives one of its own abilities, so another clause on the
-- same card can refer to it: named, never positional.
--
-- Joins Effect.ArmDelayedTrigger to Face.delayedAbilities (CR 603.7), and
-- Modification.LoseNamedAbility to the ability it removes (CR 613.1f).
newtype AbilityName = MkAbilityName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)
