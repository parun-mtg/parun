{-# LANGUAGE Safe #-}

module Parun.Codec.CreatePartSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CreatePart as CreatePart
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CreatePart as CreatePart
import qualified Parun.Types.Quantity as Quantity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CreatePart" $ do
  Spec.it s "MkCreatePart" $
    CommonSpec.assertCodec
      s
      (CreatePart.codec Common.text)
      (CreatePart.MkCreatePart {CreatePart.quantity = Quantity.Literal 1, CreatePart.card = Text.pack "Wolf Token"})
      " {\"quantity\":{\"type\":\"Literal\",\"value\":1},\"card\":\"Wolf Token\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (CreatePart.codec Common.text)
