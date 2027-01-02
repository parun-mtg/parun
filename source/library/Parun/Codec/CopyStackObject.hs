{-# LANGUAGE Safe #-}

module Parun.Codec.CopyStackObject where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CopyException as CopyException
import qualified Parun.Codec.CopyTargets as CopyTargets
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets

-- | Each key is ELIDED at its default: CR 707.10's @Copied@ targets, a count of
-- one, @copier@ for "the player under whose control it was put on the stack",
-- @exceptions@ and @slot@ where none is printed, @carrier@ and @chapter@.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (CopyStackObject.CopyStackObject ability)
codec abilityCodec =
  Fields.object $
    CopyStackObject.MkCopyStackObject
      <$> Fields.required "ref" ObjectRef.codec CopyStackObject.ref
      <*> Fields.defaulted "targets" CopyTargets.defaultValue CopyTargets.codec CopyStackObject.targets
      <*> Fields.defaulted "quantity" CopyStackObject.defaultQuantity Quantity.codec CopyStackObject.quantity
      <*> Fields.defaulted "copier" CopyStackObject.defaultCopier PlayerRef.codec CopyStackObject.copier
      <*> Fields.defaulted "exceptions" [] (Common.list (CopyException.codec Quantity.codec abilityCodec)) CopyStackObject.exceptions
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) CopyStackObject.slot
      <*> Fields.defaulted "carrier" Nothing (Common.maybe ObjectRef.codec) CopyStackObject.carrier
      <*> Fields.defaulted "chapter" Nothing (Common.maybe Common.natural) CopyStackObject.chapter
