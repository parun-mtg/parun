{-# LANGUAGE Safe #-}

module Parun.Codec.ObjectSnapshot where

import qualified Data.Set as Set
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.Zone as Zone

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec ObjectSnapshot.ObjectSnapshot
codec =
  Fields.object $
    ObjectSnapshot.MkObjectSnapshot
      <$> Fields.required "object" ObjectId.codec ObjectSnapshot.object
      <*> Fields.required "characteristics" ProjectedCharacteristics.codec ObjectSnapshot.characteristics
      <*> Fields.required "controller" (Common.maybe PlayerId.codec) ObjectSnapshot.controller
      <*> Fields.required "owner" PlayerId.codec ObjectSnapshot.owner
      <*> Fields.required "zone" Zone.codec ObjectSnapshot.zone
      <*> Fields.defaulted "home" Zone.Battlefield Zone.codec ObjectSnapshot.home
      <*> Fields.defaulted "lapsedGrants" Set.empty (Common.set Condition.codec) ObjectSnapshot.lapsedGrants
