{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCounterKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerCounterKind" $ do
  Spec.it s "Energy" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Energy
      " \"Energy\" "
  Spec.it s "Ticket" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Ticket
      " \"Ticket\" "
  Spec.it s "Poison" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Poison
      " \"Poison\" "
  Spec.it s "Rad" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Rad
      " \"Rad\" "
  Spec.it s "Experience" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Experience
      " \"Experience\" "
  Spec.it s "Merch" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Merch
      " \"Merch\" "
  Spec.it s "Spark" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Spark
      " \"Spark\" "
  Spec.it s "Token" $
    CommonSpec.assertCodec
      s
      PlayerCounterKind.codec
      PlayerCounterKind.Token
      " \"Token\" "
