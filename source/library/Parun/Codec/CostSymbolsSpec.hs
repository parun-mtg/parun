{-# LANGUAGE Safe #-}

module Parun.Codec.CostSymbolsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostSymbols as CostSymbols
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostSymbols as CostSymbols

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostSymbols" $ do
  Spec.it s "ColoredSymbols" $
    CommonSpec.assertCodec
      s
      CostSymbols.codec
      CostSymbols.ColoredSymbols
      " \"ColoredSymbols\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s CostSymbols.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CostSymbols.codec
