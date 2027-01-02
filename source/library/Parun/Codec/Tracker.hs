{-# LANGUAGE Safe #-}

module Parun.Codec.Tracker where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.SoleDesignation as SoleDesignation
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Tracker as Tracker

codec :: Codec.Codec Tracker.Tracker
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Sole" SoleDesignation.codec Tracker.Sole (\x -> case x of Tracker.Sole y -> Just y; _ -> Nothing),
      Arm.payload "CitysBlessing" PlayerId.codec Tracker.CitysBlessing (\x -> case x of Tracker.CitysBlessing y -> Just y; _ -> Nothing),
      Arm.nullary "DayAndNight" Tracker.DayAndNight
    ]

tagOf :: Tracker.Tracker -> String
tagOf x = case x of
  Tracker.Sole {} -> "Sole"
  Tracker.CitysBlessing {} -> "CitysBlessing"
  Tracker.DayAndNight {} -> "DayAndNight"
