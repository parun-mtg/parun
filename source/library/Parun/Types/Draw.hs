{-# LANGUAGE Safe #-}

module Parun.Types.Draw where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Draw arm (#1899).
--
-- The slot remembers the cards CR 121.1 put into a hand, for a later clause of
-- the same resolution: Sindbad's "draw a card and reveal it. If it isn't a land
-- card, discard it." It holds no card a replaced draw or a resized instruction
-- drew (CR 121.6c). The ids are the ones the CR 400.7 funnel ARRIVED at.
--
-- The hand is a HIDDEN zone (CR 400.2), so CR 400.7j does not let a clause find
-- the card there; the printed "and reveal it" does (CR 701.20a). A draw with no
-- reveal beside it may still COUNT what it drew, through `counted`.
--
-- The slot spans every drawer and every individual draw (CR 121.2). One card
-- drawn takes the singular binding and several take the group.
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
    among :: Maybe SlotName.SlotName,
    -- | CR 121.1: whether the cards come off the bottom of the library rather
    -- than the top -- Finally! Left-Handed Magic Cards. River Song's
    -- Parun.Types.PlayerEffect.DrawsFromBottom says it of every draw.
    fromBottom :: Bool
  }
  deriving (Eq, Ord, Show)
