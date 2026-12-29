{-# LANGUAGE Safe #-}

-- | CR 709-723: the comprehensive rules' own enumeration of card layouts. One
-- constructor per layout that has actually landed; casing on this in the closed
-- half is the same act as casing on a Phase or a Keyword (design.md section 1),
-- since these are numbered sections of the rulebook rather than the identity of
-- an effect.
module Parun.Types.Layout where

import qualified Parun.Types.CardName as CardName

data Layout
  = -- | A card with exactly one face: every card printed without a second set
    -- of characteristics, which is all but a handful of the pool.
    Normal
  | -- | CR 709.1: "Split cards have two card faces on a single card. The back
    -- of a split card is the normal Magic card back."
    Split
  | -- | CR 709.5: a Room, a split card with a shared type line. The opposite of
    -- Split above: both halves go on existing, on the stack and on the
    -- permanent (CR 709.5b's exception to CR 709.3b).
    --
    -- Its halves are SUBTRACTED rather than combined: CR 709.4's combined view
    -- is where a Room STARTS, and a permanent's locked halves are taken back
    -- out (Parun.Engine.Card.roomFace). Off the battlefield no half is locked
    -- (CR 709.5c).
    --
    -- LEFT and RIGHT are Parun.Types.Card.faces' printed order, which CR 709.5d
    -- makes load-bearing.
    Room
  | -- | CR 710.1: a flip card, whose alternative characteristics a PERMANENT
    -- has only while flipped (CR 710.1b).
    --
    -- Reaching them is a change of STATUS (CR 110.5), not a way of casting, so
    -- Card.castableFaces offers only the normal half. Not Transforming: a flip
    -- card is not double-faced (CR 701.27d, 712.1), and it keeps its color and
    -- mana cost when flipped (CR 710.1c), so the flipped read is
    -- PER-CHARACTERISTIC and not a face swap (Parun.Engine.Card.flippedFace).
    --
    -- FIRST face normal, the rest alternative (CR 710.1a).
    Flip
  | -- | CR 716.1: an adventurer card. FIRST face normal, the rest the inset
    -- frame's ALTERNATIVE characteristics (CR 716.2). Not Split, whose halves
    -- CR 709.4 combines: off the stack this has only its normal characteristics
    -- (CR 716.4).
    Adventure
  | -- | CR 721.1: an omen card, Adventure's shape above: everywhere but the
    -- stack, and on the stack when not cast as an Omen, it has only its normal
    -- characteristics (CR 721.4). Its own constructor because a resolving Omen
    -- is shuffled into its owner's library (CR 721.3d) where an Adventure is
    -- exiled (CR 716.3d).
    --
    -- FIRST face normal, the rest alternative (CR 721.2).
    Omen
  | -- | CR 723.1: a preparation card, whose inset frame holds its prepare
    -- spell. Unlike Adventure and Omen above, the inset half is never offered
    -- at cast time (CR 723.3): it is reached only through the COPY CR 723.3c
    -- mints in exile (Parun.Engine.Prepare, Parun.Engine.Card.prepareFace). In
    -- every zone the card has only its normal characteristics (CR 723.4), the
    -- stack included.
    --
    -- FIRST face normal, the rest alternative (CR 723.2).
    Preparation
  | -- | CR 712.2: a NONMODAL double-faced card, FIRST face front, the rest
    -- back. The name is the older one CR 712.1 records. Cast with its front
    -- face up by default (CR 712.8), though CR 712.8a's cast "transformed" or
    -- "converted" puts a back face on the stack, where CR 712.8b lets a player
    -- choose a MODAL card's face.
    Transforming
  | -- | CR 712.3: a MODAL double-faced card. Unlike Transforming above, a
    -- player chooses which face they are casting (CR 712.8b), and CR 712.6d's
    -- mana-value exception does not apply (CR 712.6e).
    --
    -- FIRST face front, the rest back (CR 712.3a, 712.3b).
    --
    -- Named in full because "modal" means CR 700.2's modal spells everywhere
    -- else.
    ModalDoubleFaced
  | -- | CR 713.1: a COMPONENT card of a meld pair, never the combined back
    -- face. ONE face: CR 713.1b keeps the half of the oversized face from
    -- determining anything but a melded permanent's characteristics, and the
    -- combined face lives on the ability that melds.
    --
    -- The payload is the counterpart's printed name: two cards form a pair when
    -- each names the other (CR 701.42b, 713.2), which
    -- Parun.Engine.Event.Meld.meld reads. CR 713.1c / 712.7 keep this arm off
    -- Parun.Engine.Card.turnedOver's permitted pair.
    Meld CardName.CardName
  deriving (Eq, Ord, Show)
