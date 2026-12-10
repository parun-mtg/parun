{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.BindObjects where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.BindObjects as BindObjects

codec :: Codec.Codec BindObjects.BindObjects
codec = Fields.object $ do
  objects <- Fields.required "objects" ObjectRef.codec BindObjects.objects
  slot <- Fields.required "slot" SlotName.codec BindObjects.slot
  pure
    BindObjects.MkBindObjects
      { BindObjects.objects = objects,
        BindObjects.slot = slot
      }
