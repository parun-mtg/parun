{-# LANGUAGE Safe #-}

module Parun.Codec.Moved where

import qualified Data.Sequence as Seq
import qualified Parun.Codec.AbilityWasActivated as AbilityWasActivated
import qualified Parun.Codec.Cause as Cause
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Removal as Removal
import qualified Parun.Codec.Sight as Sight.Codec
import qualified Parun.Codec.ZoneChange as ZoneChange
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Moved as Moved
import qualified Parun.Types.Sight as Sight

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. Runtime-only: GameEvent serialises transcripts,
-- never card data.
codec :: Codec.Codec Moved.Moved
codec =
  Fields.object $
    Moved.MkMoved
      <$> Fields.required "change" ZoneChange.codec Moved.change
      <*> Fields.required "characteristics" ProjectedCharacteristics.codec Moved.characteristics
      <*> Fields.required "otherArrivals" (Common.seq ObjectId.codec) Moved.otherArrivals
      -- Defaulted for the flag's reason below: a meld's entry is the only move that
      -- fills it.
      <*> Fields.defaulted "otherDepartures" Seq.empty (Common.seq ObjectId.codec) Moved.otherDepartures
      -- Defaulted rather than required, CR 608.2n's move being the only one that
      -- sets it: an ordinary move's transcript keeps the shape it had.
      <*> Fields.defaulted "duringResolution" False Common.boolean Moved.duringResolution
      -- Defaulted for the same reason: a card some player could not see
      -- leaves it unset.
      <*> Fields.defaulted "sightLeaving" Sight.Unseen Sight.Codec.codec Moved.sightLeaving
      -- Defaulted for the same reason: a move into a hidden zone or face down
      -- leaves it unset.
      <*> Fields.defaulted "seenArriving" False Common.boolean Moved.seenArriving
      -- Defaulted for the same reason: only a move an effect made sets it.
      <*> Fields.defaulted "causedBy" Nothing (Common.maybe Cause.codec) Moved.causedBy
      -- Defaulted for the same reason: only a destruction or a sacrifice sets it.
      <*> Fields.defaulted "removal" Nothing (Common.maybe Removal.codec) Moved.removal
      -- Defaulted for the same reason: a hand-built event leaves it unset.
      <*> Fields.defaulted "arrived" Nothing (Common.maybe ObjectSnapshot.codec) Moved.arrived
      -- Defaulted for the same reason: only a move made while an ability is
      -- being activated sets it.
      <*> Fields.defaulted "whileActivating" [] (Common.list AbilityWasActivated.codec) Moved.whileActivating
      -- Defaulted for the same reason: only a move onto the battlefield sets it.
      <*> Fields.defaulted "putBy" Nothing (Common.maybe PlayerId.codec) Moved.putBy
      -- Defaulted for the same reason: only a permanent entering transformed
      -- sets it.
      <*> Fields.defaulted "enteredTransformed" False Common.boolean Moved.enteredTransformed
      -- Defaulted for the same reason: only an object created off the
      -- battlefield sets it.
      <*> Fields.defaulted "fromNothing" False Common.boolean Moved.fromNothing
