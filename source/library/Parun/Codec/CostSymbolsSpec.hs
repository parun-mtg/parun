{-# LANGUAGE Safe #-}

module Parun.Codec.CostSymbolsSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CostSymbols as CostSymbols
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostSymbols as CostSymbols

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CostSymbols" $ do
  Spec.it s "ColoredSymbols" $
    Common.assertCodec
      s
      CostSymbols.codec
      CostSymbols.ColoredSymbols
      " \"ColoredSymbols\" "
  Spec.it s "round trips every constructor" $ Common.assertEnumCodec s CostSymbols.codec
  Spec.it s "has a schema" $ Common.assertHasSchema s CostSymbols.codec
