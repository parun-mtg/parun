{-# LANGUAGE Safe #-}

module Parun.Types.Trait where

import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType

-- | What two objects share: a non-empty intersection of their values, so an
-- object with none (a colourless one, a nameless one under CR 708.2a, one in no
-- sector) shares nothing. Compared between a candidate and an anchored object by
-- Parun.Types.Filter's Shares, and among members by Parun.Types.Aggregation's
-- MostSharing.
data Trait
  = -- | CR 105.2: a colour (CR 702.78a's conspire).
    Color
  | -- | CR 709.4a: a name (CR 702.60a's ripple).
    Name
  | -- | CR 108.3: the owner (CR 702.140a's mutate), never CR 109.5's "you",
    -- which is the controller. The mutate scenario "CR 702.140a a stolen mutate
    -- spell may target the owner's creature and not the caster's" proves the two
    -- part.
    Owner
  | -- | CR 108.4: the controller (Seasinger's "whose controller controls an Island").
    Controller
  | -- | CR 702.158e: a sector designation.
    Sector
  | -- | CR 205.3m: a creature type.
    CreatureType
  | -- | CR 205.3i: a land type (Hiveheart Shaman).
    LandType
  | -- | CR 205.2a: a card type, among the named ones where they are named (Gauntlets of Chaos's "one of those types").
    CardType (Maybe (Set.Set CardType.CardType))
  | -- | CR 205.2a: the whole set of card types as one value (Demonic Covenant's "share all their card types").
    CardTypeSet
  | -- | CR 202.3: a mana value (Thought Prison).
    ManaValue
  | -- | CR 508.1b: the player or planeswalker it is attacking, a battle being neither (Kitesail Skirmisher).
    Attacked
  deriving (Eq, Ord, Show)
