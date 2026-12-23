{-# LANGUAGE Safe #-}

module Parun.Codec.RoomHalfSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RoomHalf as RoomHalf
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RoomHalf as RoomHalf

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RoomHalf" $ do
  Spec.it s "LeftHalf" $
    CommonSpec.assertCodec
      s
      RoomHalf.codec
      RoomHalf.LeftHalf
      " \"LeftHalf\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s RoomHalf.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s RoomHalf.codec
