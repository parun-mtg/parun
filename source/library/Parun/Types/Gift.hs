{-# LANGUAGE Safe #-}

module Parun.Types.Gift where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Subtype as Subtype

-- | CR 702.174a's [something]: what "Gift a [something]" promises, from which
-- Parun.Engine.Keyword mints CR 702.174b's effect.
data Gift
  = -- | CR 702.174e: "Gift a card" -- the chosen player draws a card.
    Card
  | -- | CR 702.174d: "Gift a Food" -- the chosen player creates a Food token.
    Food
  | -- | CR 702.174f: "Gift a tapped Fish", a tapped 1\/1 of this type, which CR 612.2a can change.
    TappedFish Subtype.Subtype
  | -- | CR 702.174i: "Gift an Octopus", an 8\/8 of this type, which CR 612.2a can change.
    Octopus Subtype.Subtype
  | -- | CR 702.174h: "Gift a Treasure" -- the chosen player creates a Treasure token.
    Treasure
  | -- | CR 702.174g: "Gift an extra turn" -- the chosen player takes an extra turn after this one.
    ExtraTurn
  | -- | Arena's "Gift a Rhystic Study": the chosen player conjures the card onto the battlefield.
    Conjured CardName.CardName
  deriving (Eq, Ord, Show)
