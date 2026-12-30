{-# LANGUAGE Safe #-}

module Parun.Types.ZoneChangePattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DiscardMatch as DiscardMatch
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- | CR 614.1a: which zone changes a redirect intercepts.
--
-- `whenDestination` is compared against the event's current destination, so a
-- redirect naming one cannot re-fire on its own output; Nothing has no such
-- limit and rests on CR 614.5 alone.
--
-- `whoseObject` narrows by the object's owner, which the Filter's
-- Holder.Controller can't ask: CR 400.3 sends a stolen creature to its owner's
-- graveyard.
--
-- There is no from-zone field. CR 122.1h's finality row needs none, since the
-- counters behind it end as the permanent leaves (CR 122.2); a card stating a
-- from-zone would.
data ZoneChangePattern = MkZoneChangePattern
  { whenDestination :: Maybe Zone.Zone,
    whoseObject :: ControllerRelation.ControllerRelation,
    whatObject :: Filter.Filter Keyword.Keyword,
    -- | CR 701.9a: admit a move by the discard cause it carries; Nothing admits any move.
    whenDiscarded :: Maybe DiscardMatch.DiscardMatch,
    -- | CR 609.1: only a move an effect of a player so related makes; Nothing admits any move.
    causedBy :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 608.2n: only a spell's move as its resolution's last step; False admits any move.
    duringResolution :: Bool
  }
  deriving (Eq, Ord, Show)
