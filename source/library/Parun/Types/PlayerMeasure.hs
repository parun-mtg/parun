{-# LANGUAGE Safe #-}

module Parun.Types.PlayerMeasure where

import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind

-- | A number every player has, for Parun.Types.Superlative to compare across
-- the table.
data PlayerMeasure
  = -- | CR 110.1 / 613.1b: how many permanents the player controls.
    PermanentsControlled
  | -- | CR 122.1: how many counters of this kind the player has.
    CountersOf PlayerCounterKind.PlayerCounterKind
  | -- | CR 119.1: the player's life total.
    LifeTotal
  | -- | CR 402.1 / 402.3: how many cards are in the player's hand.
    CardsInHand
  | -- | CR 607.2f: the number the player last chose for the source (Object.chosenNumberBy), a player who chose none not compared (Menacing Ogre).
    ChosenNumber
  deriving (Eq, Ord, Show)
