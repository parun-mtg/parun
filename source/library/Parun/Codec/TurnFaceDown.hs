{-# LANGUAGE Safe #-}

module Parun.Codec.TurnFaceDown where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics
import qualified Parun.Types.TurnFaceDown as TurnFaceDown

-- | The listed characteristics are ELIDED when they are CR 708.2a's, so
-- Backslide -- which lists none -- writes only the ref.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (TurnFaceDown.TurnFaceDown ability)
codec abilityCodec =
  Fields.object $
    TurnFaceDown.MkTurnFaceDown
      <$> Fields.required "ref" ObjectRef.codec TurnFaceDown.ref
      <*> Fields.defaulted "characteristics" FaceDownCharacteristics.defaultValue (FaceDownCharacteristics.codec abilityCodec) TurnFaceDown.characteristics
