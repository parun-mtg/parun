{-# LANGUAGE Safe #-}

module Parun.Codec.CopyPowerToughness where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CharacteristicPT as CharacteristicPT
import qualified Parun.Codec.SetPowerToughness as SetPowerToughness
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness

codec :: (Typeable.Typeable count, Eq count) => Codec.Codec count -> Codec.Codec (CopyPowerToughness.CopyPowerToughness count)
codec countCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Numbers" (SetPowerToughness.codec countCodec) CopyPowerToughness.Numbers $ \x -> case x of
        CopyPowerToughness.Numbers y -> Just y
        _ -> Nothing,
      Arm.payload "Defined" CharacteristicPT.codec CopyPowerToughness.Defined $ \x -> case x of
        CopyPowerToughness.Defined y -> Just y
        _ -> Nothing,
      Arm.nullary "Own" CopyPowerToughness.Own
    ]

tagOf :: CopyPowerToughness.CopyPowerToughness count -> String
tagOf x = case x of
  CopyPowerToughness.Numbers {} -> "Numbers"
  CopyPowerToughness.Defined {} -> "Defined"
  CopyPowerToughness.Own -> "Own"
