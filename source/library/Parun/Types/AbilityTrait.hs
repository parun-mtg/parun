{-# LANGUAGE Safe #-}

module Parun.Types.AbilityTrait where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ManaType as ManaType

-- | What Parun.Types.Filter.HasAbility asks of one of an object's abilities,
-- of whichever of CR 113.3's kinds it is.
data AbilityTrait
  = -- | It carries this name (Musician).
    IsNamed AbilityName.AbilityName
  | -- | CR 605.1: it is a mana ability, activated (CR 605.1a) or triggered (CR 605.1b).
    IsManaAbility
  | -- | CR 702.1: it is no keyword ability (TL;DR).
    IsNotKeyword
  | -- | CR 602.1: its text is "Sacrifice this [permanent]: Add [one mana of this type]" and no more (Oddric, Lunar Marquis).
    IsSacrificeForMana ManaType.ManaType
  deriving (Eq, Ord, Show)
