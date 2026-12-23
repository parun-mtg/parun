{-# LANGUAGE Safe #-}

module Parun.Codec.SoleDesignationSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.SoleDesignation as SoleDesignation
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.SoleDesignation as SoleDesignation.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.SoleDesignation" $ do
  Spec.it s "a crown is its own name" $ do
    CommonSpec.assertCodec s SoleDesignation.codec (SoleDesignation.Type.Crown Crown.Monarch) " \"Monarch\" "
    CommonSpec.assertCodec s SoleDesignation.codec (SoleDesignation.Type.Crown Crown.HeadChef) " \"HeadChef\" "
  Spec.it s "Initiative" $ CommonSpec.assertCodec s SoleDesignation.codec SoleDesignation.Type.Initiative " \"Initiative\" "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s SoleDesignation.codec
