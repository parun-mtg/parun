{-# LANGUAGE Safe #-}

module Parun.Codec.TappedIsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TappedIs as TappedIs
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.Reference as Reference.Type
import qualified Parun.Types.TapState as TapState.Type
import qualified Parun.Types.TappedIs as TappedIs.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TappedIs" $ do
  Spec.it s "tapped is a flag" $
    CommonSpec.assertCodec s TappedIs.codec (TappedIs.Type.MkTappedIs (Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "bear"))) TapState.Type.Tapped) " {\"object\":\"$bear\",\"tapped\":true} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s TappedIs.codec
