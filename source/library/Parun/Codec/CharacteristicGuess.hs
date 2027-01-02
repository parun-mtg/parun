{-# LANGUAGE Safe #-}

module Parun.Codec.CharacteristicGuess where

import qualified Parun.Codec.Measure as Measure
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CharacteristicGuess as CharacteristicGuess

codec :: Codec.Codec CharacteristicGuess.CharacteristicGuess
codec =
  Fields.object $
    CharacteristicGuess.MkCharacteristicGuess
      <$> Fields.required "card" ObjectRef.codec CharacteristicGuess.card
      <*> Fields.required "categories" (Common.textMap id Right Measure.codec) CharacteristicGuess.categories
