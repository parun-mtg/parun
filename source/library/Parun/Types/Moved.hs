{-# LANGUAGE Safe #-}

module Parun.Types.Moved where

import Data.Sequence ((<|))
import qualified Data.Sequence as Seq
import qualified Parun.Types.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Types.Cause as Cause
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.Removal as Removal
import qualified Parun.Types.Sight as Sight
import qualified Parun.Types.ZoneChange as ZoneChange

-- | CR 400.7's zone change, plus the moving object's characteristics as of the
-- move, for a CR 608.2i look-back.
data Moved = MkMoved
  { change :: ZoneChange.ZoneChange,
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics,
    -- | CR 713.8: every arrival after `change`'s, when several cards leave as one permanent.
    --
    -- In arrival order (CR 713.8a). The departure stays one event; each later
    -- arrival also gets a GameEvent.CardArrived of its own.
    otherArrivals :: Seq.Seq ObjectId.ObjectId,
    -- | CR 701.42a / CR 713.6: every card a meld moved after `change`'s, in the order melded.
    otherDepartures :: Seq.Seq ObjectId.ObjectId,
    -- | CR 608.2n / 608.3: True only for a spell's own resolution move.
    --
    -- Its zones can't tell: a countered spell (CR 701.6a) and a fizzled one
    -- (CR 608.2b) share them.
    duringResolution :: Bool,
    -- | CR 603.10a / 701.9c: how much of the object the players saw as it left.
    --
    -- (Parun.LeavesTriggerSpec's "an exiled Seeker looks back")
    sightLeaving :: Sight.Sight,
    -- | CR 400.2: all players saw it arrive: face up in a public zone, or shown to everyone.
    seenArriving :: Bool,
    -- | CR 609.1: the resolving spell or ability that made it; Nothing for costs and rules.
    causedBy :: Maybe Cause.Cause,
    -- | CR 701.8a / 701.21a / 701.25a: the keyword action done, even if redirected (CR 614.6).
    removal :: Maybe Removal.Removal,
    -- | CR 608.2i: the leading arrival as it stood once the move finished, if it still existed.
    arrived :: Maybe ObjectSnapshot.ObjectSnapshot,
    -- | CR 602.2: the activations under way as the object moved, innermost first.
    whileActivating :: [AbilityWasActivated.AbilityWasActivated],
    -- | CR 110.2a / 116.2a / 608.3a: who put it onto the battlefield, not whose control it entered.
    putBy :: Maybe PlayerId.PlayerId,
    -- | CR 712.11a: the object entered the battlefield transformed.
    enteredTransformed :: Bool,
    -- | Created in this zone: a conjured card, or a battlefield entry redirected (CR 614.6).
    --
    -- (docs/decisions/whether-conjuring-a-card-is-a-zone-change.md)
    fromNothing :: Bool
  }
  deriving (Eq, Ord, Show)

-- | The ordinary move: one departure, one arrival, no CR 713.8 split.
moved :: ZoneChange.ZoneChange -> ProjectedCharacteristics.ProjectedCharacteristics -> Moved
moved zc pc = MkMoved {change = zc, characteristics = pc, otherArrivals = Seq.empty, otherDepartures = Seq.empty, duringResolution = False, sightLeaving = Sight.Unseen, seenArriving = False, causedBy = Nothing, removal = Nothing, arrived = Nothing, whileActivating = [], putBy = Nothing, enteredTransformed = False, fromNothing = False}

-- | CR 603.10a: could all players see the object as it left?
seenLeaving :: Moved -> Bool
seenLeaving m = sightLeaving m /= Sight.Unseen

-- | CR 400.7e's new object, in the plural CR 713.8c asks for: every incarnation
-- this move minted, first arrival first.
arrivals :: Moved -> Seq.Seq ObjectId.ObjectId
arrivals m = ZoneChange.object (change m) <| otherArrivals m

-- | CR 400.7's departed incarnations, in the plural CR 701.42a asks for: every
-- id that left its zone in this move, first departure first.
departures :: Moved -> Seq.Seq ObjectId.ObjectId
departures m = ZoneChange.departed (change m) <| otherDepartures m
