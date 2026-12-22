{-# LANGUAGE Safe #-}

module Parun.Codec.KeepOneOfTopSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.KeepOneOfTop as KeepOneOfTop
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.KeepOneOfTop as KeepOneOfTop.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.KeepOneOfTop" $ do
  -- CR 614.1a: Aladdin's Lamp.
  Spec.it s "BottomOthers" $
    Common.assertCodec
      s
      (KeepOneOfTop.codec Common.natural)
      (KeepOneOfTop.Type.BottomOthers 3)
      " {\"type\":\"BottomOthers\",\"value\":3} "
  -- CR 614.1a: Scion of Halaster.
  Spec.it s "GraveyardOther" $
    Common.assertCodec
      s
      (KeepOneOfTop.codec Common.natural)
      KeepOneOfTop.Type.GraveyardOther
      " {\"type\":\"GraveyardOther\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s (KeepOneOfTop.codec Common.natural)
