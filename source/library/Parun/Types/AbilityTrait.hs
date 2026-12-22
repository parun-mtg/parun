{-# LANGUAGE Safe #-}

module Parun.Types.AbilityTrait where

import qualified Parun.Types.AbilityName as AbilityName

-- | What Parun.Types.Filter.HasAbility asks of one of an object's abilities,
-- of whichever of CR 113.3's kinds it is.
data AbilityTrait
  = -- | It carries this name: Musician's "If it doesn't have".
    IsNamed AbilityName.AbilityName
  | -- | CR 605.1: it is a mana ability, activated (CR 605.1a) or triggered (CR
    -- 605.1b): Raggadragga, Goreguts Boss's "with a mana ability".
    IsManaAbility
  deriving (Eq, Ord, Show)
