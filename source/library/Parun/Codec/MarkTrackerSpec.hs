{-# LANGUAGE Safe #-}

module Parun.Codec.MarkTrackerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.MarkTracker as MarkTracker
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.MarkTracker as MarkTracker
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TrackerPlace as TrackerPlace

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MarkTracker" $ do
  Spec.it s "round-trips" $
    CommonSpec.assertCodec
      s
      MarkTracker.codec
      (MarkTracker.MkMarkTracker (TrackerPlace.Numbered (Quantity.Literal 3)) (Quantity.Literal 1))
      " {\"place\":{\"type\":\"Numbered\",\"value\":{\"type\":\"Literal\",\"value\":3}},\"value\":{\"type\":\"Literal\",\"value\":1}} "
