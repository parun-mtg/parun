{-# LANGUAGE Safe #-}

module Parun.Codec.ActivatorSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Activator as Activator
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Activator" $ do
  Spec.it s "the default" $
    CommonSpec.assertCodec
      s
      Activator.codec
      (Activator.Related PlayerRelation.You)
      " {\"type\":\"You\"} "
  Spec.it s "AnyPlayer" $
    CommonSpec.assertCodec
      s
      Activator.codec
      (Activator.Related PlayerRelation.AnyPlayer)
      " {\"type\":\"AnyPlayer\"} "
  Spec.it s "Opponent" $
    CommonSpec.assertCodec
      s
      Activator.codec
      (Activator.Related PlayerRelation.Opponent)
      " {\"type\":\"Opponent\"} "
  Spec.it s "Owner" $
    CommonSpec.assertCodec
      s
      Activator.codec
      Activator.Owner
      " {\"type\":\"Owner\"} "
  Spec.it s "Player" $
    CommonSpec.assertCodec
      s
      Activator.codec
      (Activator.Player (PlayerRef.Relative PlayerRelation.You))
      " {\"type\":\"Player\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Activator.codec
