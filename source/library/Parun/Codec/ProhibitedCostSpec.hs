{-# LANGUAGE Safe #-}

module Parun.Codec.ProhibitedCostSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.ProhibitedCost as ProhibitedCost
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ProhibitedCost" $ do
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ProhibitedCost.codec
