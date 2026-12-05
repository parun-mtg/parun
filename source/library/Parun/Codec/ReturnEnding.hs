{-# LANGUAGE Safe #-}

module Parun.Codec.ReturnEnding where

import qualified Parun.Codec.EventGroup as EventGroup
import qualified Parun.Codec.MonarchWatch as MonarchWatch
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.ReturnEnding as ReturnEnding

codec :: Codec.Codec ReturnEnding.ReturnEnding
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Leaves" ObjectId.codec ReturnEnding.Leaves (\x -> case x of ReturnEnding.Leaves y -> Just y; _ -> Nothing),
      Arm.payload "OpponentCrowned" MonarchWatch.codec ReturnEnding.OpponentCrowned (\x -> case x of ReturnEnding.OpponentCrowned y -> Just y; _ -> Nothing),
      Arm.payload "Planeswalked" (Common.maybe EventGroup.codec) ReturnEnding.Planeswalked (\x -> case x of ReturnEnding.Planeswalked y -> Just y; _ -> Nothing)
    ]

tagOf :: ReturnEnding.ReturnEnding -> String
tagOf x = case x of
  ReturnEnding.Leaves {} -> "Leaves"
  ReturnEnding.OpponentCrowned {} -> "OpponentCrowned"
  ReturnEnding.Planeswalked {} -> "Planeswalked"
