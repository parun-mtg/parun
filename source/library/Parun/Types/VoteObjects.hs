{-# LANGUAGE Safe #-}

module Parun.Types.VoteObjects where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.SlotName as SlotName

-- | CR 701.38b's OBJECTS, the payload of Parun.Types.VoteChoices' Objects arm:
-- the listed choices are the permanents, or the cards in @graveyards@, @filter@
-- matches, and the objects tied for most votes are bound at @slot@ for a later
-- effect of the same resolution (Council's Judgment). Each voted-for object's
-- tally rides beside them as Parun.Types.Binding's perMember.
--
-- The filter is swept ONCE, as the vote begins, so every voter has the same
-- list (CR 701.38a), less what lies outside that voter's range (CR 801.5a).
data VoteObjects = MkVoteObjects
  { filter :: Filter.Filter Keyword.Keyword,
    slot :: SlotName.SlotName,
    -- | Trap the Trespassers' "each creature with one or more votes": every
    -- object voted for is bound, not only those tied for most.
    anyVotes :: Bool,
    -- | Crime Scene's "each other creature that received at least one vote": where
    -- the objects voted for that aren't tied for most are bound.
    others :: Maybe SlotName.SlotName,
    -- | CR 109.2a: the graveyards whose cards are listed (Custodi Squire), or
    -- CR 109.2's battlefield without one.
    graveyards :: Maybe PlayerScope.PlayerScope
  }
  deriving (Eq, Ord, Show)
