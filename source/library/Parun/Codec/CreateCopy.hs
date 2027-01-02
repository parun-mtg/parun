{-# LANGUAGE Safe #-}

module Parun.Codec.CreateCopy where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CopyException as CopyException
import qualified Parun.Codec.CopyOriginal as CopyOriginal
import qualified Parun.Codec.EntryRiders as EntryRiders
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Zone as Zone.Type

-- | The count is ELIDED when it is one. So are the riders at CR 110.5b's
-- default and the CR 707.9 exceptions when the card prints none.
codec :: (Eq card, Typeable.Typeable card, Typeable.Typeable ability, Eq ability) => Codec.Codec card -> Codec.Codec ability -> Codec.Codec (CreateCopy.CreateCopy card ability)
codec cardCodec abilityCodec =
  Fields.object $
    CreateCopy.MkCreateCopy
      <$> Fields.defaulted "quantity" CreateCopy.defaultQuantity Quantity.codec CreateCopy.quantity
      <*> Fields.required "original" (CopyOriginal.codec cardCodec) CreateCopy.original
      <*> Fields.defaulted "riders" EntryRiders.defaultValue (EntryRiders.codec abilityCodec) CreateCopy.riders
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) CreateCopy.slot
      <*> Fields.defaulted "exceptions" [] (Common.list (CopyException.codec Quantity.codec abilityCodec)) CreateCopy.exceptions
      <*> Fields.defaulted "creator" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec CreateCopy.creator
      <*> Fields.defaulted "linked" False Common.boolean CreateCopy.linked
      <*> Fields.defaulted "linkExiled" Nothing (Common.maybe SlotName.codec) CreateCopy.linkExiled
      <*> Fields.defaulted "zone" Zone.Type.Battlefield Zone.codec CreateCopy.zone
