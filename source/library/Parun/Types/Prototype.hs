{-# LANGUAGE Safe #-}

module Parun.Types.Prototype where

import qualified Parun.Types.ManaCost as ManaCost

-- | The payload of Parun.Types.Keyword's Prototype arm: the second set of mana
-- cost, power and toughness characteristics CR 719.1 prints in a prototype
-- card's inset frame (CR 702.160a).
--
-- power and toughness are Integers rather than Parun.Types.Power and
-- Parun.Types.Toughness: the inset box is a printed number, and CR 208.2's star
-- is printed once, in the normal box.
data Prototype = MkPrototype
  { cost :: ManaCost.ManaCost,
    power :: Integer,
    toughness :: Integer
  }
  deriving (Eq, Ord, Show)
