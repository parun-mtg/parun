{-# LANGUAGE Safe #-}

module Parun.Codec.NameLikeness where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.NameLikeness as NameLikeness

codec :: Codec.Codec NameLikeness.NameLikeness
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "SameManaCost" ObjectRef.codec NameLikeness.SameManaCost (\x -> case x of NameLikeness.SameManaCost y -> Just y; _ -> Nothing),
      Arm.payload "SameManaValue" ObjectRef.codec NameLikeness.SameManaValue (\x -> case x of NameLikeness.SameManaValue y -> Just y; _ -> Nothing)
    ]

tagOf :: NameLikeness.NameLikeness -> String
tagOf x = case x of
  NameLikeness.SameManaCost {} -> "SameManaCost"
  NameLikeness.SameManaValue {} -> "SameManaValue"
