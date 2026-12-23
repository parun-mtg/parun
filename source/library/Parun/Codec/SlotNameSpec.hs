{-# LANGUAGE Safe #-}

module Parun.Codec.SlotNameSpec where

import qualified Data.Either as Either
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SlotName" $ do
  Spec.it s "MkSlotName" $
    CommonSpec.assertCodec
      s
      SlotName.codec
      (SlotName.MkSlotName (Text.pack "target"))
      " \"target\" "

  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s SlotName.codec

  Spec.it s "rejects a non-string" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " 1 ") >>= Codec.decode SlotName.codec))
      "expected a decode failure"
