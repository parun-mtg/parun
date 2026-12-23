{-# LANGUAGE Safe #-}

module Parun.Codec.TapStateSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.TapState as TapState
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.TapState as TapState

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TapState" $ do
  Spec.it s "Untapped" $
    CommonSpec.assertCodec
      s
      TapState.codec
      TapState.Untapped
      " \"Untapped\" "
  Spec.it s "Tapped" $
    CommonSpec.assertCodec
      s
      TapState.codec
      TapState.Tapped
      " \"Tapped\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s TapState.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TapState.codec
  Spec.it s "flag writes tapped as true and untapped as false" $ do
    CommonSpec.assertCodec s TapState.flag TapState.Tapped " true "
    CommonSpec.assertCodec s TapState.flag TapState.Untapped " false "
