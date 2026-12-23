{-# LANGUAGE Safe #-}

module Parun.Codec.ManaAddedCauseSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaAddedCause as ManaAddedCause
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ManaAddedCause as ManaAddedCause

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaAddedCause" $ do
  Spec.it s "ManaAbility" $
    CommonSpec.assertCodec
      s
      ManaAddedCause.codec
      ManaAddedCause.ManaAbility
      " \"ManaAbility\" "
  Spec.it s "Resolution" $
    CommonSpec.assertCodec
      s
      ManaAddedCause.codec
      ManaAddedCause.Resolution
      " \"Resolution\" "
  -- Parun.Codec.RevealCauseSpec's reason: Arm.enum derives the arm list, so this
  -- is what would catch a constructor the derivation missed.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s ManaAddedCause.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s ManaAddedCause.codec
