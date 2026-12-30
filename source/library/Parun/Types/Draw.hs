{-# LANGUAGE Safe #-}

module Parun.Types.Draw where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Draw arm.
--
-- `slot` remembers the cards CR 121.1 put into a hand, across every drawer and
-- every individual draw (CR 121.2), under the ids they arrived with (CR 400.7).
-- It holds no card a replaced draw or a resized instruction drew (CR 121.6c).
-- One card takes the singular binding and several take the group.
--
-- The hand is hidden, so a clause may act on the card only where the text also
-- reveals it (CR 400.7j, 701.20a). A draw with no reveal may still count what
-- it drew, through `counted`.
data Draw = MkDraw
  { player :: PlayerRef.PlayerRef,
    quantity :: Quantity.Quantity,
    slot :: Maybe SlotName.SlotName,
    -- | CR 121.1 / 608.2c: binds who drew a card this way, a CR 614 replacement's draws included.
    --
    -- `slot` cannot answer it, since CR 121.6c keeps a replacement's cards out
    -- of it.
    drawers :: Maybe SlotName.SlotName,
    -- | CR 121.1 / 608.2c: binds every card "drawn this way", a replaced draw's
    -- included (CR 614.11a;
    -- docs/decisions/whose-draws-count-as-cards-drawn-this-way.md).
    counted :: Maybe SlotName.SlotName,
    -- | CR 121.2a: binds the cards the instruction drew at whatever count a
    -- replacement left it
    -- (docs/decisions/whether-one-of-them-reaches-the-cards-of-an-enlarged-draw.md).
    among :: Maybe SlotName.SlotName,
    -- | CR 121.1: whether the cards come off the bottom of the library rather than the top.
    fromBottom :: Bool
  }
  deriving (Eq, Ord, Show)
