{-# LANGUAGE Safe #-}

module Parun.Types.Trait where

import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType

-- | What two objects share: a non-empty intersection of their values, so an
-- object with none, such as a colourless one, shares nothing.
data Trait
  = -- | CR 105.2: a colour.
    Color
  | -- | CR 709.4a: a name.
    Name
  | -- | CR 201.1: a complete word of a name.
    NameWord
  | -- | CR 201.1: the letter a name begins with, spaces and punctuation ignored (CR 123.6d).
    NameInitial
  | -- | CR 108.3: the owner, never the controller (data/scenarios/mutate).
    Owner
  | -- | CR 108.4: the controller.
    Controller
  | -- | CR 702.158e: a sector designation.
    Sector
  | -- | CR 205.3m: a creature type.
    CreatureType
  | -- | CR 205.3i: a land type.
    LandType
  | -- | CR 205.2a: a card type, among the named ones where they are named.
    CardType (Maybe (Set.Set CardType.CardType))
  | -- | CR 205.2a: the whole set of card types as one value.
    CardTypeSet
  | -- | CR 202.3: a mana value.
    ManaValue
  | -- | CR 508.1b: the player or planeswalker it is attacking, a battle being neither.
    Attacked
  | -- | An artist of the printing it is, on the faces it shows, or the one an effect gave it (CR 109.3: no characteristic).
    Artist
  | -- | The illustration of the printing it is, a land's alone; none with an art sticker on it (CR 123.9).
    Illustration
  | -- | Its printing's watermark, no characteristic (CR 109.3).
    Watermark
  | -- | CR 207.2c / 701 / 702: a keyword or ability word, by name alone (RulesText.namedAbilities).
    NamedAbility
  deriving (Eq, Ord, Show)
