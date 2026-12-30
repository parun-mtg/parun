{-# LANGUAGE Safe #-}

module Parun.Codec.AmassKind where

import qualified Parun.Codec.Color as Codec.Color
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AmassKind as AmassKind
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Subtype as Subtype.Type

codec :: Codec.Codec AmassKind.AmassKind
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Army" Subtype.codec (\y -> AmassKind.Army y Color.Black) (\x -> case x of AmassKind.Army y Color.Black -> Just y; _ -> Nothing),
      Arm.payload "ArmyOf" armyCodec (uncurry AmassKind.Army) (\x -> case x of AmassKind.Army y color | color /= Color.Black -> Just (y, color); _ -> Nothing),
      Arm.nullary "EmpowerJace" AmassKind.EmpowerJace
    ]

tagOf :: AmassKind.AmassKind -> String
tagOf x = case x of
  AmassKind.Army _ Color.Black -> "Army"
  AmassKind.Army {} -> "ArmyOf"
  AmassKind.EmpowerJace {} -> "EmpowerJace"

-- An Army whose token isn't black.
armyCodec :: Codec.Codec (Subtype.Type.Subtype, Color.Color)
armyCodec =
  Fields.object $
    (,)
      <$> Fields.required "subtype" Subtype.codec fst
      <*> Fields.required "color" Codec.Color.codec snd
