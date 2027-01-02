{-# LANGUAGE Safe #-}

-- | CR 709-723: the comprehensive rules' own enumeration of card layouts, so
-- casing on this in the closed half is the same act as casing on a Phase or a
-- Keyword.
module Parun.Types.Layout where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.RoomHalf as RoomHalf

data Layout
  = -- | A card with exactly one face.
    Normal
  | -- | CR 709.1: a split card, two faces on a single card.
    Split
  | -- | CR 709.5: a Room, a split card with a shared type line, both halves on the permanent.
    --
    -- Its locked halves are SUBTRACTED from CR 709.4's combined view
    -- (Parun.Engine.Card.roomFace). LEFT and RIGHT are Parun.Types.Card.faces'
    -- printed order (CR 709.5d).
    --
    -- Given a half, a copy of that one alone, its only face (CR 709.5b).
    Room (Maybe RoomHalf.RoomHalf)
  | -- | CR 710.1: a flip card. FIRST face normal, the rest alternative (CR 710.1a).
    --
    -- Flipping is a change of STATUS (CR 110.5), not a way of casting. The
    -- flipped read is PER-CHARACTERISTIC and not a face swap, color and mana
    -- cost staying (CR 710.1c).
    Flip
  | -- | CR 716.1: an adventurer card. FIRST face normal, the rest the inset frame's (CR 716.2).
    Adventure
  | -- | CR 721.1: an omen card. FIRST face normal, the rest alternative (CR 721.2).
    Omen
  | -- | CR 723.1: a preparation card. FIRST face normal, the rest alternative (CR 723.2).
    --
    -- Unlike Adventure and Omen, the inset half is never offered at cast time
    -- (CR 723.3): it is reached only through the COPY CR 723.3c mints in exile.
    Preparation
  | -- | CR 712.2: a NONMODAL double-faced card. FIRST face front, the rest back.
    Transforming
  | -- | CR 712.3: a MODAL double-faced card. FIRST face front, the rest back (CR 712.3a, 712.3b).
    ModalDoubleFaced
  | -- | CR 713.1: a COMPONENT card of a meld pair, by its counterpart's printed name.
    --
    -- ONE face, never the combined back one, which lives on the ability that
    -- melds (CR 713.1b). Two cards form a pair when each names the other
    -- (CR 701.42b, 713.2).
    Meld CardName.CardName
  deriving (Eq, Ord, Show)
