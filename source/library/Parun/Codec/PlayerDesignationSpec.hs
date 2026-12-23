{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerDesignationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerDesignation as PlayerDesignation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerDesignation as PlayerDesignation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerDesignation" $ do
  Spec.it s "CitysBlessing" $
    CommonSpec.assertCodec
      s
      PlayerDesignation.codec
      PlayerDesignation.CitysBlessing
      " \"CitysBlessing\" "
  Spec.it s "EnduringStory" $
    CommonSpec.assertCodec
      s
      PlayerDesignation.codec
      PlayerDesignation.EnduringStory
      " \"EnduringStory\" "
  -- Parun.Codec.DesignationSpec's closing case, and for its reason: Arm.enum
  -- derives the arm list from the type, so this is what would catch a
  -- constructor the derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s PlayerDesignation.codec
