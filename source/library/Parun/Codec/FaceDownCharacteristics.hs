{-# LANGUAGE Safe #-}

module Parun.Codec.FaceDownCharacteristics where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.Power as Power
import qualified Parun.Codec.Toughness as Toughness
import qualified Parun.Codec.TypeLine as TypeLine
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.FaceDownCharacteristics as FaceDownCharacteristics

-- | Every key is DEFAULTED to CR 708.2a's value, so a card lists only what its
-- own text lists.
--
-- No card in the pool writes the KEYWORDS key, which only a RULE's listing
-- names (CR 702.168b, 701.58a); it is on the wire so the codec is not lossy.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (FaceDownCharacteristics.FaceDownCharacteristics ability)
codec abilityCodec =
  Fields.object $
    FaceDownCharacteristics.MkFaceDownCharacteristics
      <$> Fields.defaulted "typeLine" (FaceDownCharacteristics.typeLine FaceDownCharacteristics.defaultValue) TypeLine.codec FaceDownCharacteristics.typeLine
      <*> Fields.defaulted "power" (FaceDownCharacteristics.power FaceDownCharacteristics.defaultValue) (Common.maybe Power.codec) FaceDownCharacteristics.power
      <*> Fields.defaulted "toughness" (FaceDownCharacteristics.toughness FaceDownCharacteristics.defaultValue) (Common.maybe Toughness.codec) FaceDownCharacteristics.toughness
      <*> Fields.defaulted "keywords" (FaceDownCharacteristics.keywords FaceDownCharacteristics.defaultValue) (Common.set Keyword.codec) FaceDownCharacteristics.keywords
      <*> Fields.defaulted "abilities" [] (Common.list abilityCodec) FaceDownCharacteristics.abilities
