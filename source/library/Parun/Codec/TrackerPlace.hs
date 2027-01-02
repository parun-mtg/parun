{-# LANGUAGE Safe #-}

module Parun.Codec.TrackerPlace where

import qualified Data.Typeable as Typeable
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.TrackerPlace as TrackerPlace

-- | The number codec is a PARAMETER for Parun.Codec.Plus's reason.
codec :: (Typeable.Typeable number) => Codec.Codec number -> Codec.Codec (TrackerPlace.TrackerPlace number)
codec numberCodec =
  Arm.tagged
    tagOf
    [ Arm.payload "Numbered" numberCodec TrackerPlace.Numbered (\x -> case x of TrackerPlace.Numbered y -> Just y; _ -> Nothing),
      Arm.payload "Worded" Common.text TrackerPlace.Worded (\x -> case x of TrackerPlace.Worded y -> Just y; _ -> Nothing)
    ]

tagOf :: TrackerPlace.TrackerPlace number -> String
tagOf x = case x of
  TrackerPlace.Numbered {} -> "Numbered"
  TrackerPlace.Worded {} -> "Worded"
