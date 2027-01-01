{-# LANGUAGE Safe #-}

module Parun.Codec.SearchBudgetSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SearchBudget as SearchBudget
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Playout as Playout.Type
import qualified Parun.Types.SearchBudget as SearchBudget.Type
import qualified Parun.Types.SearchMethod as SearchMethod.Type

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SearchBudget" $ do
  Spec.it s "every setting under its own name" $
    CommonSpec.assertCodec
      s
      SearchBudget.codec
      (SearchBudget.Type.MkSearchBudget 1 2 3 4 Playout.Type.Polar 5 6 7 SearchMethod.Type.Flat)
      " {\"samples\":1,\"turns\":2,\"prompts\":3,\"candidates\":4,\"playout\":\"Polar\",\"mistakes\":5,\"margin\":6,\"finals\":7,\"method\":\"Flat\"} "
