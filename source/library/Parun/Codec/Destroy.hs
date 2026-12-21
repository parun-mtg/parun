{-# LANGUAGE Safe #-}

module Parun.Codec.Destroy where

import qualified Parun.Codec.DestroyedPermanents as DestroyedPermanents
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.Regenerability as Regenerability
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Destroy as Destroy

-- | Each of the three bound slots is ELIDED when absent, so a card that says
-- nothing about counting its sweep writes only the two keys it always did. That
-- elision was previously a third array element recovered by JSON TYPE; as a
-- named key it is just an absent key, and nothing has to be told apart (#1305).
codec :: Codec.Codec Destroy.Destroy
codec =
  Fields.object $
    Destroy.MkDestroy
      <$> Fields.required "ref" ObjectRef.codec Destroy.ref
      <*> Fields.required "regenerability" Regenerability.codec Destroy.regenerability
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) Destroy.slot
      <*> Fields.defaulted "buried" Nothing (Common.maybe SlotName.codec) Destroy.buried
      <*> Fields.defaulted "permanents" Nothing (Common.maybe DestroyedPermanents.codec) Destroy.permanents
