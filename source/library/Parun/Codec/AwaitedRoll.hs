{-# LANGUAGE Safe #-}

module Parun.Codec.AwaitedRoll where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.RollTrigger as RollTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AwaitedRoll as AwaitedRoll

codec :: Codec.Codec AwaitedRoll.AwaitedRoll
codec =
  Fields.object $
    AwaitedRoll.MkAwaitedRoll
      <$> Fields.required "controller" PlayerId.codec AwaitedRoll.controller
      <*> Fields.required "roll" RollTrigger.codec AwaitedRoll.roll
