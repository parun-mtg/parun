{-# LANGUAGE Safe #-}

module Parun.Codec.SetEntry where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SetEntry as SetEntry

-- | A bare object, `digital` written only where True.
codec :: Codec.Codec SetEntry.SetEntry
codec =
  Fields.object $
    SetEntry.MkSetEntry
      <$> Fields.required "name" Common.text SetEntry.name
      <*> Fields.required "released" Common.text SetEntry.released
      <*> Fields.required "type" Common.text SetEntry.kind
      <*> Fields.defaulted "digital" False Common.boolean SetEntry.digital
