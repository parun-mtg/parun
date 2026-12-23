{-# LANGUAGE Safe #-}

module Parun.Codec.LifeGainRewriteSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeGainRewrite as LifeGainRewrite
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.Scaling as Scaling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeGainRewrite" $ do
  -- Boon Reflection's "you gain twice that much life instead".
  Spec.it s "Scaled" $
    CommonSpec.assertCodec
      s
      LifeGainRewrite.codec
      (LifeGainRewrite.Scaled (Scaling.Multiply 2))
      " {\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}} "
  -- Lich's "draw that many cards instead".
  Spec.it s "DrawInstead" $
    CommonSpec.assertCodec
      s
      LifeGainRewrite.codec
      LifeGainRewrite.DrawInstead
      " {\"type\":\"DrawInstead\"} "
  -- Tainted Remedy's "that player loses that much life instead".
  Spec.it s "LoseInstead" $
    CommonSpec.assertCodec
      s
      LifeGainRewrite.codec
      LifeGainRewrite.LoseInstead
      " {\"type\":\"LoseInstead\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeGainRewrite.codec
