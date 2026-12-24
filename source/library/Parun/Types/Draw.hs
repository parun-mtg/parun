{-# LANGUAGE Safe #-}

module Parun.Types.Draw where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Draw arm (#1899).
--
-- "These players, this many" plus the slot the cards CR 121.1 put into a hand are
-- remembered under, so a later clause of the same resolution can say "it":
-- Shahrazad and Sindbad's "draw a card and reveal it. If it isn't a land card,
-- discard it." Absent for every draw nothing looks back at. It holds no card a
-- replaced draw or a resized instruction drew (CR 121.6c).
--
-- A type of its own rather than a fourth field on Parun.Types.PlayerQuantity, and
-- that record's haddock is where the rule is written: a Maybe carried for exactly
-- one of a shared record's users turns the field's absence back into how a reader
-- tells which arm it is looking at. Parun.Types.Mill is the same spin-out.
--
-- The ids bound are the ones the CR 400.7 funnel ARRIVED at -- rule 121.1 puts
-- the card into the hand, rule 400.7 makes that a new object, and a later clause
-- names the card in the zone it moved to. Mill's posture.
--
-- What lets a clause find it there is CR 701.20a rather than CR 400.7j: the hand
-- is a HIDDEN zone (CR 400.2), so rule 400.7j's "public zone" allowance does not
-- reach it, and it is the printed "and reveal it" that keeps the card findable --
-- rule 701.20a leaves a revealed card revealed "for as long as necessary to
-- complete the parts of the effect that card is relevant to". A draw with no
-- reveal beside it may still COUNT what it drew, which asks nothing of the
-- cards, through `counted`.
--
-- ACROSS drawers and across the individual draws CR 121.2 breaks an instruction
-- into, since the slot is one name and no reader is per-player. One card drawn
-- takes the singular binding and several take the group, which is every other
-- group binder's split.
data Draw = MkDraw
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    slot :: Maybe SlotName.SlotName,
    -- | CR 121.1 / 608.2c: the slot the PLAYERS who drew a card this way are
    -- remembered under, a CR 614 replacement's draws included: Cut a Deal's
    -- rulings count an opponent whose draw was doubled once and one whose draw
    -- was replaced not at all. `slot` cannot answer it, since CR 121.6c keeps a
    -- replacement's cards out of it. Absent for every draw nothing asks this of.
    drawers :: Maybe SlotName.SlotName,
    -- | CR 121.1 / 608.2c: the slot every card "drawn this way" is remembered
    -- under, to be counted: `slot`'s, and those the same player drew in a
    -- replaced draw's place (CR 614.11a), which `slot` leaves out
    -- (docs/decisions/whose-draws-count-as-cards-drawn-this-way.md).
    counted :: Maybe SlotName.SlotName,
    -- | CR 121.2a: the slot the cards the instruction drew are remembered under
    -- at whatever count a replacement left it, Soldevi Sage's "then discard one
    -- of them"; `slot` holds none of a resized instruction's
    -- (docs/decisions/whether-one-of-them-reaches-the-cards-of-an-enlarged-draw.md).
    among :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
