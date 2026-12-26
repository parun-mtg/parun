{-# LANGUAGE Safe #-}

module Parun.Codec.Viewpoint where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.Viewpoint as Viewpoint

codec :: Codec.Codec Viewpoint.Viewpoint
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Seat" PlayerId.codec Viewpoint.Seat (\x -> case x of Viewpoint.Seat y -> Just y; _ -> Nothing),
      Arm.nullary "Public" Viewpoint.Public,
      Arm.nullary "EverySeat" Viewpoint.EverySeat,
      Arm.nullary "Everything" Viewpoint.Everything
    ]

tagOf :: Viewpoint.Viewpoint -> String
tagOf x = case x of
  Viewpoint.Seat {} -> "Seat"
  Viewpoint.Public -> "Public"
  Viewpoint.EverySeat -> "EverySeat"
  Viewpoint.Everything -> "Everything"
