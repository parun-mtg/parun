{-# LANGUAGE Safe #-}

module Parun.Types.ZoneChangePattern where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DiscardMatch as DiscardMatch
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone

-- | CR 614.1a: which zone changes a redirect intercepts. Rest in Peace is (Just
-- Graveyard, Related AnyPlayer, Or [IsCard, IsToken]), so no copy of a spell
-- (CR 707.10).
--
-- `whenDestination` is compared against the event's CURRENT destination, so a
-- redirect naming one cannot re-fire on its own output. Nothing is CR 702.34a's
-- "instead of putting it anywhere else" and has no such self-limit: it rests on
-- CR 614.5 alone, Parun.Engine.Event.Core.loop dropping a candidate already
-- applied.
--
-- `whoseObject` narrows by the object's OWNER. It cannot ride the Filter, whose
-- HeldBy Holder.Controller asks who CONTROLS a candidate: CR 400.3 sends a
-- stolen creature to its owner's graveyard.
--
-- `whatObject` spells CR 702.34a's "exile THIS card" as `Filter.IsSource`, and
-- `And []` admits any object.
--
-- There is no FROM-zone field. CR 122.1h's finality row names one ("from the
-- battlefield") but needs none: it is minted per permanent by
-- Parun.Engine.Projection.finalityOf, and CR 122.2 ends the counters as the
-- permanent leaves, so the row is no candidate anywhere else. A CARD stating a
-- from-zone would need the field.
data ZoneChangePattern = MkZoneChangePattern
  { whenDestination :: Maybe Zone.Zone,
    whoseObject :: ControllerRelation.ControllerRelation,
    whatObject :: Filter.Filter Keyword.Keyword,
    -- | CR 701.9a: admit a move by the discard cause it carries -- Library of
    -- Leng's `Only ByEffect`, Abandoned Sarcophagus's `Except
    -- ToPayCyclingCost`. Nothing admits any move.
    whenDiscarded :: Maybe DiscardMatch.DiscardMatch,
    -- | CR 609.1: admit only a move a spell or ability's effect makes, its
    -- controller in this relation to the candidate's "you" -- Obstinate
    -- Baloth's "a spell or ability an opponent controls causes". Nothing admits
    -- any move, caused or not.
    causedBy :: Maybe PlayerRelation.PlayerRelation,
    -- | CR 608.2n: admit only a spell's move as the last step of its own
    -- resolution -- Rod of Absorption's "instead of putting it into a graveyard
    -- as it resolves", which a countered spell (CR 701.6a) and one that doesn't
    -- resolve (CR 608.2b) escape. False admits any move.
    duringResolution :: Bool
  }
  deriving (Eq, Ord, Show)
