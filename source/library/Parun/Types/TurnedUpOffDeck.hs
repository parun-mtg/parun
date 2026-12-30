{-# LANGUAGE Safe #-}

module Parun.Types.TurnedUpOffDeck where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SideDeck as SideDeck

-- | A player turned up the top card of a side deck: set a scheme in motion, one
-- already face up included (CR 701.32b), planeswalked (CR 701.31b, CR 901.11)
-- or encountered a phenomenon (CR 312.5). Off a planar deck, 'card' is what the
-- player planeswalked to (CR 701.31d).
data TurnedUpOffDeck = MkTurnedUpOffDeck
  { deck :: SideDeck.SideDeck,
    player :: PlayerId.PlayerId,
    card :: ObjectId.ObjectId,
    -- | CR 701.31d / 901.11b: what was planeswalked away from, by face-up id; empty for a scheme.
    awayFrom :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
