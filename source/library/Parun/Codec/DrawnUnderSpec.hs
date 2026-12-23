{-# LANGUAGE Safe #-}

module Parun.Codec.DrawnUnderSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DrawnUnder as DrawnUnder
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DrawnUnder as DrawnUnder
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.RevealTiming as RevealTiming

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DrawnUnder" $ do
  Spec.it s "MkDrawnUnder" $
    CommonSpec.assertCodec
      s
      DrawnUnder.codec
      (DrawnUnder.MkDrawnUnder {DrawnUnder.under = ObjectId.MkObjectId 7, DrawnUnder.timing = RevealTiming.OnceCast})
      " {\"under\":7,\"timing\":\"OnceCast\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DrawnUnder.codec
