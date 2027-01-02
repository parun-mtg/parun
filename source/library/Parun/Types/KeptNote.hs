{-# LANGUAGE Safe #-}

module Parun.Types.KeptNote where

import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | What Parun.Types.NoteKind's InGame writes on a list, each
-- number, name, type or colour one Parun.Types.DraftNote.
data KeptNote
  = -- | A number (The Keeper of Dark Pacts).
    Number Quantity.Quantity
  | -- | CR 201.4: the card name last chosen for the source (The Keeper of Favorite Cards).
    ChosenName
  | -- | CR 205.3m: one creature type not listed yet of the object in this slot, its player's choice.
    CreatureTypeOf SlotName.SlotName
  | -- | CR 105.1: two colours in place of the whole list: this slot's object's if it has exactly two, else of its player's choice.
    TwoColors (Maybe SlotName.SlotName)
  deriving (Eq, Ord, Show)
