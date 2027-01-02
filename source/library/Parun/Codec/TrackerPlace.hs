{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerPlace where

import qualified Data.Typeable as Typeable
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.TrackerPlace as TrackerPlace

-- | The player and number codecs are PARAMETERS for Parun.Codec.Plus's reason.
codec :: (Typeable.Typeable player, Typeable.Typeable number) => Codec.Codec player -> Codec.Codec number -> Codec.Codec (TrackerPlace.TrackerPlace player number)
codec playerCodec numberCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Numbered" numberCodec TrackerPlace.Numbered (\x -> case x of TrackerPlace.Numbered y -> Just y; _ -> Nothing),
      Arm.payload "Worded" Common.text TrackerPlace.Worded (\x -> case x of TrackerPlace.Worded y -> Just y; _ -> Nothing),
      Arm.payload "OfPlayer" playerCodec TrackerPlace.OfPlayer (\x -> case x of TrackerPlace.OfPlayer y -> Just y; _ -> Nothing)
    ]

tagOf :: TrackerPlace.TrackerPlace player number -> String
tagOf x = case x of
  TrackerPlace.Numbered {} -> "Numbered"
  TrackerPlace.Worded {} -> "Worded"
  TrackerPlace.OfPlayer {} -> "OfPlayer"
