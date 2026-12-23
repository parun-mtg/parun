{-# LANGUAGE Safe #-}

module Parun.Codec.TransformRSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TransformR as TransformR
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.TransformR as TransformR
import qualified Parun.Types.TransformRewrite as TransformRewrite

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TransformR" $ do
  Spec.it s "MkTransformR (Sephiroth, One-Winged Angel)" $
    CommonSpec.assertCodec
      s
      (TransformR.codec Common.text)
      ( TransformR.MkTransformR
          { TransformR.matching = Filter.IsSource,
            TransformR.rewrite = TransformRewrite.RunEffects (Seq.singleton (Text.pack "emblem"))
          }
      )
      " {\"matching\":{\"type\":\"IsSource\"},\"rewrite\":{\"type\":\"RunEffects\",\"value\":[\"emblem\"]}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (TransformR.codec Common.text)
