{-# LANGUAGE Safe #-}

module Parun.Types.PlayerMeasure where

import qualified Parun.Types.Measure as Measure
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
  | -- | CR 608.2d: the number the player last chose for the source (ObjectChoices.numberBy), a player who chose none not compared (Menacing Ogre).
    ChosenNumber
  | -- | CR 401.2: the Measure of the top card of the player's library, a player with an empty library not compared (Psychic Battle).
    TopCardOfLibrary Measure.Measure
  deriving (Eq, Ord, Show)
