{-# LANGUAGE Safe #-}

module Parun.Codec.ShuffleIntoLibrary where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ShuffleIntoLibrary as ShuffleIntoLibrary

-- | The library-naming ref and the slot are elided when absent.
codec :: Codec.Codec ShuffleIntoLibrary.ShuffleIntoLibrary
codec =
  Fields.object $
    ShuffleIntoLibrary.MkShuffleIntoLibrary
      <$> Fields.defaulted "library" Nothing (Common.maybe PlayerRef.codec) ShuffleIntoLibrary.library
      <*> Fields.required "ref" ObjectRef.codec ShuffleIntoLibrary.ref
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) ShuffleIntoLibrary.slot
