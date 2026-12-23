{-# LANGUAGE Safe #-}

module Parun.Codec.CastingPermission where

import qualified Parun.Codec.FlashPermission as FlashPermission
import qualified Parun.Codec.ZonePermission as ZonePermission
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CastingPermission as CastingPermission

codec :: Codec.Codec CastingPermission.CastingPermission
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "CastFromLibraryWhileSearching" CastingPermission.CastFromLibraryWhileSearching,
      Arm.payload "CastFrom" ZonePermission.codec CastingPermission.CastFrom (\x -> case x of CastingPermission.CastFrom y -> Just y; _ -> Nothing),
      Arm.nullary "PlayFromGraveyard" CastingPermission.PlayFromGraveyard,
      Arm.payload "CastAsThoughItHadFlash" FlashPermission.codec CastingPermission.CastAsThoughItHadFlash (\x -> case x of CastingPermission.CastAsThoughItHadFlash y -> Just y; _ -> Nothing)
    ]

tagOf :: CastingPermission.CastingPermission -> String
tagOf x = case x of
  CastingPermission.CastFromLibraryWhileSearching {} -> "CastFromLibraryWhileSearching"
  CastingPermission.CastFrom {} -> "CastFrom"
  CastingPermission.PlayFromGraveyard {} -> "PlayFromGraveyard"
  CastingPermission.CastAsThoughItHadFlash {} -> "CastAsThoughItHadFlash"
