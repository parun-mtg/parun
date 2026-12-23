{-# LANGUAGE Safe #-}

module Parun.Codec.KeepOneOfTopSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeepOneOfTop as KeepOneOfTop
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeepOneOfTop" $ do
  -- CR 614.1a: Aladdin's Lamp.
  Spec.it s "BottomOthers" $
    CommonSpec.assertCodec
      s
      (KeepOneOfTop.codec Common.natural)
      (KeepOneOfTop.Type.BottomOthers 3)
      " {\"type\":\"BottomOthers\",\"value\":3} "
  -- CR 614.1a: Scion of Halaster.
  Spec.it s "GraveyardOther" $
    CommonSpec.assertCodec
      s
      (KeepOneOfTop.codec Common.natural)
      KeepOneOfTop.Type.GraveyardOther
      " {\"type\":\"GraveyardOther\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (KeepOneOfTop.codec Common.natural)
