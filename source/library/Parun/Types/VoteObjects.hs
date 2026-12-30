{-# LANGUAGE Safe #-}

module Parun.Types.VoteObjects where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.38b: the objects @filter@ matches, as the listed choices. The ones
-- tied for most votes are bound at @slot@, each with its tally, for a later
-- effect of the same resolution.
--
-- The filter is swept once, as the vote begins, so every voter has the same
-- list (CR 701.38a), less what lies outside that voter's range (CR 801.5a).
data VoteObjects = MkVoteObjects
  { filter :: Filter.Filter Keyword.Keyword,
    slot :: SlotName.SlotName,
    -- | Whether every object voted for is bound, and not only those tied for most.
    anyVotes :: Bool,
    -- | Where the objects voted for that aren't tied for most are bound.
    others :: Maybe SlotName.SlotName,
    -- | CR 109.2a: the graveyards whose cards are listed; Nothing is the battlefield (CR 109.2).
    graveyards :: Maybe PlayerScope.PlayerScope
  }
  deriving (Eq, Ord, Show)
