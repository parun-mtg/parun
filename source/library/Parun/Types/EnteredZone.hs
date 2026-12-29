{-# LANGUAGE Safe #-}

module Parun.Types.EnteredZone where

import qualified Data.Set as Set
import qualified Parun.Types.EntryWindow as EntryWindow
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- | CR 400.7: which zone change made the candidate the object it is now, and
-- when -- the payload of Parun.Types.Filter's EnteredThisTurn.
data EnteredZone = MkEnteredZone
  { -- | The zone the candidate arrived in.
    to :: Zone.Zone,
    -- | The zones it may have come from; empty admits any.
    from :: Set.Set Zone.Zone,
    -- | The turns the arrival may have happened in.
    --
    -- Unprinted: a hand beside a window other than this turn.
    -- Parun.Codec.EnteredZone refuses it.
    window :: EntryWindow.EntryWindow,
    -- | CR 110.2: how the player it entered the battlefield under stands to
    -- the perspective; Nothing admits any.
    --
    -- Unprinted: a relation beside another zone or window.
    -- Parun.Codec.EnteredZone refuses it.
    under :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 701.9a / 400.7k: whether the arrival must have been a discard, or
    -- a declined madness card's move out of the exile its discard sent it to;
    -- False admits any.
    --
    -- Unprinted: a discard beside a zone other than the graveyard or a window
    -- other than this turn. Parun.Codec.EnteredZone refuses it.
    discarded :: Bool
  }
  deriving (Eq, Ord, Show)
