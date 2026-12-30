{-# LANGUAGE Safe #-}

module Parun.Types.AttackCostScope where

import qualified Data.Set as Set
import qualified Parun.Types.AttackTargetKind as AttackTargetKind

-- | WHICH ANNOUNCEMENTS a printed cost to attack covers -- the object axis of
-- Parun.Types.AttackCost, read against CR 508.1b's announcement.
data AttackCostScope
  = -- | CR 109.5 / 508.1b: attacks on "you" and what is yours, by CR 506.3's kinds.
    --
    -- Unprinted: a battle among the kinds, or none. Parun.Codec.AttackCostScope
    -- refuses both.
    Protecting (Set.Set AttackTargetKind.AttackTargetKind)
  | -- | CR 508.1c: every attack, whoever it is aimed at, the source's controller included.
    EveryAttack
  deriving (Eq, Ord, Show)
