{-# LANGUAGE Safe #-}

module Parun.Codec.LosableDesignationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LosableDesignation as LosableDesignation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Designation as Designation
import qualified Parun.Types.LosableDesignation as LosableDesignation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LosableDesignation" $ do
  Spec.it s "Mark" $
    CommonSpec.assertCodec
      s
      LosableDesignation.codec
      (LosableDesignation.Mark Designation.Suspected)
      " {\"type\":\"Mark\",\"value\":\"Suspected\"} "
  Spec.it s "Goaded" $
    CommonSpec.assertCodec
      s
      LosableDesignation.codec
      LosableDesignation.Goaded
      " {\"type\":\"Goaded\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LosableDesignation.codec
