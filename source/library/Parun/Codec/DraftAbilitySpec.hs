{-# LANGUAGE Safe #-}

module Parun.Codec.DraftAbilitySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DraftAbility as DraftAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.DraftAbility as DraftAbility.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DraftAbility" $ do
  Spec.it s "FaceUp" $
    CommonSpec.assertCodec s DraftAbility.codec DraftAbility.Type.FaceUp " {\"type\":\"FaceUp\"} "

  Spec.it s "DraftAtRandom" $
    CommonSpec.assertCodec s DraftAbility.codec (DraftAbility.Type.DraftAtRandom 3) " {\"type\":\"DraftAtRandom\",\"value\":3} "

  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DraftAbility.codec
