{-# LANGUAGE Safe #-}

module Parun.Codec.LoopOrder where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.LoopOrder as LoopOrder

codec :: Codec.Codec LoopOrder.LoopOrder
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Apnap" LoopOrder.Apnap,
      Arm.payload "StartingWith" PlayerRef.codec LoopOrder.StartingWith (\x -> case x of LoopOrder.StartingWith y -> Just y; _ -> Nothing),
      Arm.nullary "ByController" LoopOrder.ByController
    ]

tagOf :: LoopOrder.LoopOrder -> String
tagOf x = case x of
  LoopOrder.Apnap {} -> "Apnap"
  LoopOrder.StartingWith {} -> "StartingWith"
  LoopOrder.ByController {} -> "ByController"
