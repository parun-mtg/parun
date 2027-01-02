{-# LANGUAGE Safe #-}

module Parun.Codec.LifeLossRSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Effect as Effect
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.LifeLossR as LifeLossR
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LifeLossPattern as LifeLossPattern
import qualified Parun.Types.LifeLossR as LifeLossR
import qualified Parun.Types.LifeLossRewrite as LifeLossRewrite
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LifeLossR" $ do
  -- CR 614.1a / 120.4c: Worship.
  Spec.it s "MkLifeLossR" $
    CommonSpec.assertCodec
      s
      (LifeLossR.codec (Effect.codec Card.codec (GrantedAbility.codec Card.codec)))
      ( LifeLossR.MkLifeLossR
          LifeLossPattern.MkLifeLossPattern
            { LifeLossPattern.whose = ControllerRelation.Related PlayerRelation.You,
              LifeLossPattern.whichCause = Just LifeLossCause.ByDamage
            }
          (LifeLossRewrite.LeaveAtLeast 1)
      )
      " {\"matching\":{\"whose\":{\"type\":\"You\"},\"whichCause\":\"ByDamage\"},\"rewrite\":{\"type\":\"LeaveAtLeast\",\"value\":1}} "
