{-# LANGUAGE Safe #-}

module Parun.Types.Prototype where

import qualified Parun.Types.ManaCost as ManaCost

-- | The payload of Parun.Types.Keyword's Prototype arm: the card's second mana
-- cost, power and toughness (CR 719.1, CR 702.160a).
data Prototype = MkPrototype
  { cost :: ManaCost.ManaCost,
    power :: Integer,
    toughness :: Integer
  }
  deriving (Eq, Ord, Show)
