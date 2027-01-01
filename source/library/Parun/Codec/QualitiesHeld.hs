{-# LANGUAGE Safe #-}

module Parun.Codec.QualitiesHeld where

import qualified Parun.Codec.HeldShare as HeldShare
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.HeldShare as HeldShare.Type
import qualified Parun.Types.QualitiesHeld as QualitiesHeld

-- | Keyed by field, @share@ defaulting to Some.
codec :: Codec.Codec QualitiesHeld.QualitiesHeld
codec =
  Fields.object $
    QualitiesHeld.MkQualitiesHeld
      <$> Fields.required "slot" SlotName.codec QualitiesHeld.slot
      <*> Fields.defaulted "share" HeldShare.Type.Some HeldShare.codec QualitiesHeld.share
