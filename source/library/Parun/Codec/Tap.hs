{-# LANGUAGE Safe #-}

module Parun.Codec.Tap where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Tap as Tap

-- | The bound slot and the tapper are ELIDED when absent.
codec :: Codec.Codec Tap.Tap
codec =
  Fields.object $
    Tap.MkTap
      <$> Fields.required "ref" ObjectRef.codec Tap.ref
      <*> Fields.defaulted "tapped" Nothing (Common.maybe SlotName.codec) Tap.tapped
      <*> Fields.defaulted "tapper" Nothing (Common.maybe PlayerRef.codec) Tap.tapper
