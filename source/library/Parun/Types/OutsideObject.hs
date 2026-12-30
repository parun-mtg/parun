{-# LANGUAGE Safe #-}

module Parun.Types.OutsideObject where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 730.4: one object in a game that is on hold, as the subgame sees it,
-- keyed in GameState.outsideObjects by the id it has out there, by which its
-- departure is applied when this game ends.
--
-- No characteristics beyond the status below: a main-game effect means nothing
-- here (CR 730.1b), so the card is read from its printed face
-- (Parun.Engine.Projection.View.viewOfCard).
data OutsideObject = MkOutsideObject
  { owner :: PlayerId.PlayerId,
    printing :: PrintingId.PrintingId,
    -- | CR 110.5: its face-up/face-down status out there; what crosses is face up (CR 708.9).
    facing :: Facing.Facing,
    -- | CR 713.8 / 731.3: the cards that arrive if it is brought in, in its source's order.
    --
    -- `eligible` reads `printing`, which for a melded permanent is the combined
    -- face (CR 713.5c), never these.
    cards :: NonEmpty.NonEmpty ComponentCard.ComponentCard
  }
  deriving (Eq, Ord, Show)
