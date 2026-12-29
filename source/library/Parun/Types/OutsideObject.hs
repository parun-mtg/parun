{-# LANGUAGE Safe #-}

module Parun.Types.OutsideObject where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 730.4: one object in a game that is on hold, as the subgame sees it.
-- Keyed in GameState.outsideObjects by the id the card has out there, which is
-- the only handle the outer frame needs to apply the departure when this game
-- ends.
--
-- No characteristics of its own beyond the status below: CR 730.1b gives a
-- main-game effect no meaning here, so the card is read from its printed face
-- (Parun.Engine.Projection.View.viewOfCard). The owner is carried because CR
-- 108.3b scopes every reach outside the game to the acting player's own cards.
data OutsideObject = MkOutsideObject
  { owner :: PlayerId.PlayerId,
    printing :: PrintingId.PrintingId,
    -- | CR 110.5: the out-there object's face-up/face-down status, which CR
    -- 730.1b does not keep out: Parun.Engine.Event.Outside.eligible reads a
    -- face-down entry through Parun.Engine.Card.faceDownFace (CR 708.2a).
    --
    -- Only `eligible` reads it. What crosses is the card, face up (CR 708.9,
    -- 400.7).
    facing :: Facing.Facing,
    -- | CR 713.8 / 731.3: the cards that arrive if it is brought in -- one for
    -- a card, every card component of a melded or merged permanent, in the
    -- order its source lists them, each keeping its identity (CR 108.3, 730.4a).
    -- `printing` above is the face `eligible` reads, CR 713.5c's combined face
    -- for a melded one.
    cards :: NonEmpty.NonEmpty ComponentCard.ComponentCard
  }
  deriving (Eq, Ord, Show)
