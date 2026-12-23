{-# LANGUAGE Safe #-}

module Parun.Codec.StickerKindSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.StickerKind as StickerKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.StickerKind as StickerKind

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.StickerKind" $ do
  Spec.it s "Art" $ CommonSpec.assertCodec s StickerKind.codec StickerKind.Art " \"Art\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s StickerKind.codec
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s StickerKind.codec
