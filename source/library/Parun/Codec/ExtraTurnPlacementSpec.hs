{-# LANGUAGE Safe #-}

module Parun.Codec.ExtraTurnPlacementSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExtraTurnPlacement as ExtraTurnPlacement
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExtraTurnPlacement as ExtraTurnPlacement

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExtraTurnPlacement" $ do
  Spec.it s "TakersNextTurn" $
    CommonSpec.assertCodec
      s
      ExtraTurnPlacement.codec
      ExtraTurnPlacement.TakersNextTurn
      " \"TakersNextTurn\" "
