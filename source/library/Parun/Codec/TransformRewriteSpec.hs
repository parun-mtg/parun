{-# LANGUAGE Safe #-}

module Parun.Codec.TransformRewriteSpec where

import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TransformRewrite as TransformRewrite
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TransformRewrite as TransformRewrite

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TransformRewrite" $ do
  Spec.it s "RunEffects (Sephiroth, One-Winged Angel)" $
    CommonSpec.assertCodec s (TransformRewrite.codec Common.text) (TransformRewrite.RunEffects (Seq.singleton (Text.pack "emblem"))) " {\"type\":\"RunEffects\",\"value\":[\"emblem\"]} "
  Spec.it s "ChoosePlayer (Shinryu, Transcendent Rival)" $
    CommonSpec.assertCodec s (TransformRewrite.codec Common.text) (TransformRewrite.ChoosePlayer PlayerRelation.Opponent) " {\"type\":\"ChoosePlayer\",\"value\":\"Opponent\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (TransformRewrite.codec Common.text)
