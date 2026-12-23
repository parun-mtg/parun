{-# LANGUAGE Safe #-}

module Parun.Codec.ManaInstead where

import qualified Parun.Codec.ColorWording as ColorWording
import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ColorWording as ColorWording.Type
import qualified Parun.Types.ManaInstead as ManaInstead
import qualified Parun.Types.ManaType as ManaType.Type

codec :: Codec.Codec ManaInstead.ManaInstead
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "OfType" ofTypeCodec (uncurry ManaInstead.OfType) (\x -> case x of ManaInstead.OfType y z -> Just (y, z); _ -> Nothing),
      Arm.nullary "AnyColor" ManaInstead.AnyColor,
      Arm.nullary "ChosenColor" ManaInstead.ChosenColor
    ]

-- OfType's payload: which type of mana, and how the card states it.
ofTypeCodec :: Codec.Codec (ManaType.Type.ManaType, ColorWording.Type.ColorWording)
ofTypeCodec =
  Fields.object $
    (,)
      <$> Fields.required "manaType" ManaType.codec fst
      <*> Fields.defaulted "wording" ColorWording.Type.Unwritten ColorWording.codec snd

tagOf :: ManaInstead.ManaInstead -> String
tagOf x = case x of
  ManaInstead.OfType {} -> "OfType"
  ManaInstead.AnyColor {} -> "AnyColor"
  ManaInstead.ChosenColor {} -> "ChosenColor"
