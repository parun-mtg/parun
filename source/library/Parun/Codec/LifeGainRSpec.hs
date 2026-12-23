{-# LANGUAGE Safe #-}

module Parun.Codec.LifeGainRSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LifeGainR as LifeGainR
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.LifeGainCause as LifeGainCause
import qualified Parun.Types.LifeGainR as LifeGainR
import qualified Parun.Types.LifeGainRewrite as LifeGainRewrite
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Scaling as Scaling

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeGainR" $ do
  -- CR 614.1a / 119.10: Boon Reflection.
  Spec.it s "MkLifeGainR" $
    CommonSpec.assertCodec
      s
      LifeGainR.codec
      ( LifeGainR.MkLifeGainR
          (ControllerRelation.Related PlayerRelation.You)
          LifeGainCause.AnyCause
          (LifeGainRewrite.Scaled (Scaling.Multiply 2))
      )
      " {\"whose\":{\"type\":\"You\"},\"rewrite\":{\"type\":\"Scaled\",\"value\":{\"type\":\"Multiply\",\"value\":2}}} "
  -- CR 609.1: Rain of Gore.
  Spec.it s "MkLifeGainR (ByOwnSpellOrAbility)" $
    CommonSpec.assertCodec
      s
      LifeGainR.codec
      ( LifeGainR.MkLifeGainR
          (ControllerRelation.Related PlayerRelation.AnyPlayer)
          LifeGainCause.ByOwnSpellOrAbility
          LifeGainRewrite.LoseInstead
      )
      " {\"whose\":{\"type\":\"AnyPlayer\"},\"whichCause\":\"ByOwnSpellOrAbility\",\"rewrite\":{\"type\":\"LoseInstead\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LifeGainR.codec
