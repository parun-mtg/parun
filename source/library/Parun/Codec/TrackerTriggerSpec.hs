{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerTriggerSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TrackerTrigger as TrackerTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TrackerPlace as TrackerPlace
import qualified Parun.Types.TrackerTrigger as TrackerTrigger

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TrackerTrigger" $ do
  Spec.it s "what it moves from" $
    CommonSpec.assertCodec
      s
      TrackerTrigger.codec
      (TrackerTrigger.MkTrackerTrigger (TrackerPlace.Worded (Text.pack "doom")) (Just 1) Nothing)
      " {\"place\":{\"type\":\"Worded\",\"value\":\"doom\"},\"from\":1} "
  Spec.it s "what it hits" $
    CommonSpec.assertCodec
      s
      TrackerTrigger.codec
      (TrackerTrigger.MkTrackerTrigger (TrackerPlace.OfPlayer PlayerRelation.AnyPlayer) Nothing (Just 5))
      " {\"place\":{\"type\":\"OfPlayer\",\"value\":\"AnyPlayer\"},\"to\":5} "
