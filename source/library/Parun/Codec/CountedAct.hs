{-# LANGUAGE Safe #-}

module Parun.Codec.CountedAct where

import qualified Data.Sequence as Seq
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerAction as PlayerAction
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CountedAct as CountedAct

codec :: Codec.Codec CountedAct.CountedAct
codec =
  Fields.object $
    CountedAct.MkCountedAct
      <$> Fields.required "action" PlayerAction.codec CountedAct.action
      <*> Fields.required "player" PlayerId.codec CountedAct.player
      <*> Fields.required "value" Common.natural CountedAct.value
      <*> Fields.optional "total" Common.natural CountedAct.total
      <*> Fields.defaulted "cards" Seq.empty (Common.seq ObjectId.codec) CountedAct.cards
