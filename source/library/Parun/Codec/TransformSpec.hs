{-# LANGUAGE Safe #-}

module Parun.Codec.TransformSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Transform as Transform
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Transform as Transform.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Transform" $ do
  let target = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "target"))
      codec = Transform.codec Common.text
  Spec.it s "MkTransform, a third side" $
    CommonSpec.assertCodec
      s
      codec
      (Transform.Type.MkTransform target (Just (Text.pack "Horror")))
      " {\"ref\":{\"type\":\"InSlot\",\"value\":\"target\"},\"into\":\"Horror\"} "
  Spec.it s "rejects one with no third side" $
    Spec.assertBool s (Either.isLeft (Codec.decode codec (Codec.encode codec (Transform.Type.plain target)))) "a plain transform is a Transform"
