{-# LANGUAGE Safe #-}

module Parun.Codec.PowerToughnessIsSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PowerToughnessIs as PowerToughnessIs
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Label as Label.Type
import qualified Parun.Types.PowerToughnessIs as PowerToughnessIs.Type
import qualified Parun.Types.Reference as Reference.Type

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PowerToughnessIs" $ do
  Spec.it s "an object and its power and toughness" $
    CommonSpec.assertCodec s PowerToughnessIs.codec (PowerToughnessIs.Type.MkPowerToughnessIs (Reference.Type.Labelled (Label.Type.MkLabel (Text.pack "bear"))) 2 (-1)) " {\"object\":\"$bear\",\"power\":2,\"toughness\":-1} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s PowerToughnessIs.codec
