{-# LANGUAGE Safe #-}

module Parun.Codec.LoopMembersSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoopMembers as LoopMembers
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.LoopMembers as LoopMembers

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoopMembers" $ do
  Spec.it s "Every" $
    CommonSpec.assertCodec
      s
      LoopMembers.codec
      LoopMembers.Every
      " \"Every\" "
  Spec.it s "AnyNumber" $
    CommonSpec.assertCodec
      s
      LoopMembers.codec
      LoopMembers.AnyNumber
      " \"AnyNumber\" "
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s LoopMembers.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s LoopMembers.codec
