{-# LANGUAGE Safe #-}

module Parun.Codec.CastsCounted where

import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.CastsCounted as CastsCounted

-- | Tagged rather than an enum, since one arm carries an event group.
codec :: Codec.Codec CastsCounted.CastsCounted
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "EachTurn" CastsCounted.EachTurn,
      Arm.nullary "FromNow" CastsCounted.FromNow,
      Arm.payload "Since" EventGroup.codec CastsCounted.Since (\x -> case x of CastsCounted.Since y -> Just y; _ -> Nothing)
    ]

tagOf :: CastsCounted.CastsCounted -> String
tagOf x = case x of
  CastsCounted.EachTurn -> "EachTurn"
  CastsCounted.FromNow -> "FromNow"
  CastsCounted.Since {} -> "Since"
