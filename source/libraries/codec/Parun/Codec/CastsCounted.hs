module Parun.Codec.CastsCounted where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.CastsCounted as CastsCounted

-- | Tagged rather than an enum, since one arm carries a count.
codec :: Codec.Codec CastsCounted.CastsCounted
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "EachTurn" CastsCounted.EachTurn,
      Arm.nullary "FromNow" CastsCounted.FromNow,
      Arm.payload "AfterFirst" Common.natural CastsCounted.AfterFirst (\x -> case x of CastsCounted.AfterFirst y -> Just y; _ -> Nothing)
    ]

tagOf :: CastsCounted.CastsCounted -> String
tagOf x = case x of
  CastsCounted.EachTurn -> "EachTurn"
  CastsCounted.FromNow -> "FromNow"
  CastsCounted.AfterFirst {} -> "AfterFirst"
