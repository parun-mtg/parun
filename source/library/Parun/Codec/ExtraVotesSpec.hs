{-# LANGUAGE Safe #-}

module Parun.Codec.ExtraVotesSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExtraVotes as ExtraVotes
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExtraVotes as ExtraVotes

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExtraVotes" $ do
  Spec.it s "Mandatory" $
    CommonSpec.assertCodec s ExtraVotes.codec (ExtraVotes.Mandatory 1) " {\"type\":\"Mandatory\",\"value\":1} "
  Spec.it s "Optional" $
    CommonSpec.assertCodec s ExtraVotes.codec (ExtraVotes.Optional 2) " {\"type\":\"Optional\",\"value\":2} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ExtraVotes.codec
