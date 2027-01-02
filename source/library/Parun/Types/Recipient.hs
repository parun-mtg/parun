{-# LANGUAGE Safe #-}

module Parun.Types.Recipient where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PileDraw as PileDraw
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Tracker as Tracker

-- | CR 510.1: combat damage is assigned to a blocking creature, or to the player,
-- planeswalker or battle being attacked. Ord because it is a Map key.
data Recipient
  = ToCreature ObjectId.ObjectId
  | -- | CR 115.4 / 510.1b: a planeswalker. The projection, not this tag, says what damage does.
    ToPlaneswalker ObjectId.ObjectId
  | -- | CR 115.4 / 510.1b: a battle. Its damage's results come off its projection, not this tag.
    ToBattle ObjectId.ObjectId
  | ToPlayer PlayerId.PlayerId
  | -- | A spell or a permanent, named generically rather than by CR 115.4's kinds.
    ToObject ObjectId.ObjectId
  | -- | CR 406.4: a face-down pile, only OFFERED: a random card replaces it as the target.
    ToPile PileDraw.PileDraw
  | -- | A gameplay tracker no object carries, which only PermanentPartner.Trackers offers.
    ToTracker Tracker.Tracker
  deriving (Eq, Ord, Show)

-- | The object a recipient names; Nothing for a player (CR 115.1), for a pile,
-- which names a set of cards (CR 406.4), and for a tracker.
objectOf :: Recipient -> Maybe ObjectId.ObjectId
objectOf r = case r of
  ToCreature oid -> Just oid
  ToPlaneswalker oid -> Just oid
  ToBattle oid -> Just oid
  ToObject oid -> Just oid
  ToPlayer _ -> Nothing
  ToPile _ -> Nothing
  ToTracker _ -> Nothing

-- | The player a recipient names. Exhaustive, so that a new arm breaks this
-- build rather than answering Nothing by default.
playerOf :: Recipient -> Maybe PlayerId.PlayerId
playerOf r = case r of
  ToPlayer pid -> Just pid
  ToCreature _ -> Nothing
  ToPlaneswalker _ -> Nothing
  ToBattle _ -> Nothing
  ToObject _ -> Nothing
  ToPile _ -> Nothing
  ToTracker _ -> Nothing

-- | The tracker a recipient names.
trackerOf :: Recipient -> Maybe Tracker.Tracker
trackerOf r = case r of
  ToTracker tracker -> Just tracker
  ToCreature _ -> Nothing
  ToPlaneswalker _ -> Nothing
  ToBattle _ -> Nothing
  ToPlayer _ -> Nothing
  ToObject _ -> Nothing
  ToPile _ -> Nothing

-- | Whether two recipients name the same player, object or tracker, whichever of
-- CR 115.4's pools tagged them. False for a pile, which names no one thing.
sameReferent :: Recipient -> Recipient -> Bool
sameReferent a b = case a of
  ToPile _ -> False
  _ -> referent a == referent b

-- | A recipient without the CR 115.4 pool that tagged it: one key per player,
-- object or tracker, for a Map or Set that sameReferent would have to walk.
referent :: Recipient -> Recipient
referent r = maybe r ToObject (objectOf r)

-- | What a map holds for the player or object a recipient names, under whichever
-- tags, by 'sameReferent'.
atReferent :: Recipient -> Map.Map Recipient a -> [a]
atReferent r = Map.elems . Map.filterWithKey (\key _ -> sameReferent r key)

-- | The first set's recipients that name nothing the second names, by
-- 'sameReferent'.
withoutReferents :: Set.Set Recipient -> Set.Set Recipient -> Set.Set Recipient
withoutReferents recipients others =
  let named = Set.map referent others
   in Set.filter (\r -> Set.notMember (referent r) named) recipients
