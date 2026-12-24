{-# LANGUAGE Safe #-}

module Parun.Codec.BindObjects where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PickedAct as PickedAct
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BindObjects as BindObjects

codec :: Codec.Codec BindObjects.BindObjects
codec =
  Fields.object $
    BindObjects.MkBindObjects
      <$> Fields.required "objects" ObjectRef.codec BindObjects.objects
      <*> Fields.required "slot" SlotName.codec BindObjects.slot
      <*> Fields.defaulted "act" Nothing (Common.maybe PickedAct.codec) BindObjects.act
