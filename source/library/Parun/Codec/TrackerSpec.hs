{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Tracker as Tracker
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SoleDesignation as SoleDesignation
import qualified Parun.Types.Tracker as Tracker

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Tracker" $ do
  Spec.it s "Sole" $
    CommonSpec.assertCodec
      s
      Tracker.codec
      (Tracker.Sole SoleDesignation.Initiative)
      " {\"type\":\"Sole\",\"value\":\"Initiative\"} "
  Spec.it s "CitysBlessing" $
    CommonSpec.assertCodec
      s
      Tracker.codec
      (Tracker.CitysBlessing (PlayerId.MkPlayerId 2))
      " {\"type\":\"CitysBlessing\",\"value\":2} "
  Spec.it s "DayAndNight" $
    CommonSpec.assertCodec
      s
      Tracker.codec
      Tracker.DayAndNight
      " {\"type\":\"DayAndNight\"} "
