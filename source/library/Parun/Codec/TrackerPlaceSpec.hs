{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerPlaceSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.TrackerPlace as TrackerPlace
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerId as PlayerId.Type
import qualified Parun.Types.TrackerPlace as TrackerPlace

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TrackerPlace" $ do
  Spec.it s "Numbered" $
    CommonSpec.assertCodec
      s
      (TrackerPlace.codec PlayerId.codec Common.natural)
      (TrackerPlace.Numbered 7)
      " {\"type\":\"Numbered\",\"value\":7} "
  Spec.it s "Worded" $
    CommonSpec.assertCodec
      s
      (TrackerPlace.codec PlayerId.codec Common.natural)
      (TrackerPlace.Worded (Text.pack "artifact"))
      " {\"type\":\"Worded\",\"value\":\"artifact\"} "
  Spec.it s "OfPlayer" $
    CommonSpec.assertCodec
      s
      (TrackerPlace.codec PlayerId.codec Common.natural)
      (TrackerPlace.OfPlayer (PlayerId.Type.MkPlayerId 1))
      " {\"type\":\"OfPlayer\",\"value\":1} "
