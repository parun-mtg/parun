{-# LANGUAGE Safe #-}

module Parun.Codec.WhenSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.When as When
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.EndingStep as EndingStep.Type
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Phase as Phase.Type
import qualified Parun.Types.When as When.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.When" $ do
  Spec.it s "a turn, a flat step and a player" $
    CommonSpec.assertCodec s When.codec (When.Type.MkWhen 2 (Phase.Type.Ending EndingStep.Type.EndStep) (Label.Type.MkLabel (Text.pack "bob")) 0) " {\"turn\":2,\"step\":\"EndStep\",\"player\":\"bob\"} "
  Spec.it s "a subgame's moment, at its depth (CR 730.1a)" $
    CommonSpec.assertCodec s When.codec (When.Type.MkWhen 1 (Phase.Type.Ending EndingStep.Type.EndStep) (Label.Type.MkLabel (Text.pack "bob")) 1) " {\"turn\":1,\"step\":\"EndStep\",\"player\":\"bob\",\"depth\":1} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s When.codec
