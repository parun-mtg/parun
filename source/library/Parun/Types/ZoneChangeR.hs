{-# LANGUAGE Safe #-}

module Parun.Types.ZoneChangeR where

import qualified Data.Sequence as Seq
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.WithCounters as WithCounters
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneChangePattern as ZoneChangePattern

-- | The zone change intercepted, the zone the object goes to instead, and what
-- else is done with the move.
data ZoneChangeR effect = MkZoneChangeR
  { matching :: ZoneChangePattern.ZoneChangePattern,
    destination :: Zone.Zone,
    -- | CR 701.20a: show the moving card to all players.
    revealing :: Bool,
    -- | CR 701.24a: shuffle the library the card goes to, its owner's.
    shuffling :: Bool,
    -- | CR 401.2: the end of the library a redirect into one uses; ignored for other zones.
    position :: LibraryPosition.LibraryPosition,
    -- | CR 614.1a: whether the row's controller is asked; declining leaves the event standing.
    optional :: Bool,
    -- | CR 122.1 / 614.1a: the counters it arrives with, dropped if a later row redirects it.
    counters :: Maybe WithCounters.WithCounters,
    -- | CR 614.1a / 614.6: what the modified event does beside the move.
    --
    -- The moved object is bound as it last existed (CR 608.2h) under
    -- Parun.Engine.Binding.departedPermanent, and as it arrived (CR 400.7)
    -- under became or, in a hand, handArrival.
    riders :: Seq.Seq effect
  }
  deriving (Eq, Ord, Show)
