{-# LANGUAGE Safe #-}

module Parun.Codec.RequirementAritySpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.RequirementArity as RequirementArity
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.RequirementArity as RequirementArity

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.RequirementArity" $ do
  Spec.it s "EachSubject" $
    CommonSpec.assertCodec
      s
      RequirementArity.codec
      RequirementArity.EachSubject
      " \"EachSubject\" "
  Spec.it s "AnySubject" $
    CommonSpec.assertCodec
      s
      RequirementArity.codec
      RequirementArity.AnySubject
      " \"AnySubject\" "
