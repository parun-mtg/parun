{-# LANGUAGE Safe #-}

module Parun.Types.AttackCostScope where

import qualified Data.Set as Set
import qualified Parun.Types.AttackTargetKind as AttackTargetKind

-- | WHICH ANNOUNCEMENTS a printed cost to attack covers -- the object axis of
-- Parun.Types.AttackCost, read against CR 508.1b's announcement.
--
-- NOT a Filter. What is protected is a player together with the permanents that
-- player controls, which is not a statement about an object's characteristics,
-- and CR 508.1b's announcement arrives as a Parun.Types.AttackTarget rather than
-- as a candidate to be matched.
data AttackCostScope
  = -- | CR 109.5 / 508.1b: attacks on "you" and what is yours, by CR 506.3's
    -- kinds, Parun.Types.CantAttackPlayer's `kinds`: Ghostly Prison's player
    -- alone, Sphere of Safety's player and planeswalkers, Onakke Oathkeeper's
    -- planeswalkers alone (CR 306.6).
    --
    -- Unprinted: a battle among the kinds, or none. Parun.Codec.AttackCostScope
    -- refuses both.
    Protecting (Set.Set AttackTargetKind.AttackTargetKind)
  | -- | CR 508.1c: every attack, whoever it is aimed at, the source's controller
    -- included: Oppressive Rays, Exalted Dragon, War Tax.
    EveryAttack
  deriving (Eq, Ord, Show)
