{-# LANGUAGE Safe #-}

module Parun.Codec.CharacteristicPT where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CharacteristicPT as CharacteristicPT

-- | A card face's characteristic-defining pair and a projection's alike.
codec :: Codec.Codec CharacteristicPT.CharacteristicPT
codec =
  Fields.object $
    CharacteristicPT.MkCharacteristicPT
      <$> Fields.required "power" Quantity.codec CharacteristicPT.power
      <*> Fields.required "toughness" Quantity.codec CharacteristicPT.toughness
