{-# LANGUAGE Safe #-}

module Parun.Codec.NumberClass where

import qualified Parun.Codec.Parity as Parity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.NumberClass as NumberClass

codec :: Codec.Codec NumberClass.NumberClass
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Prime" NumberClass.Prime,
      Arm.payload "OfParity" Parity.codec NumberClass.OfParity (\x -> case x of NumberClass.OfParity y -> Just y; _ -> Nothing),
      Arm.payload "Exactly" Common.natural NumberClass.Exactly (\x -> case x of NumberClass.Exactly y -> Just y; _ -> Nothing),
      Arm.nullary "Square" NumberClass.Square,
      Arm.nullary "Fibonacci" NumberClass.Fibonacci,
      Arm.nullary "LazyCaterer" NumberClass.LazyCaterer
    ]

tagOf :: NumberClass.NumberClass -> String
tagOf x = case x of
  NumberClass.Prime -> "Prime"
  NumberClass.OfParity {} -> "OfParity"
  NumberClass.Exactly {} -> "Exactly"
  NumberClass.Square -> "Square"
  NumberClass.Fibonacci -> "Fibonacci"
  NumberClass.LazyCaterer -> "LazyCaterer"
