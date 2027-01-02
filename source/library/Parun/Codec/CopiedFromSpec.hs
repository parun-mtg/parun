{-# LANGUAGE Safe #-}

module Parun.Codec.CopiedFromSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CopiedFrom as CopiedFrom
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CopiedFrom as CopiedFrom

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CopiedFrom" $ do
  Spec.it s "OracleReference" $
    CommonSpec.assertCodec
      s
      CopiedFrom.codec
      CopiedFrom.OracleReference
      " \"OracleReference\" "
  Spec.it s "TheGame" $
    CommonSpec.assertCodec
      s
      CopiedFrom.codec
      CopiedFrom.TheGame
      " \"TheGame\" "
