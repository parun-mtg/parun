{-# LANGUAGE Safe #-}

module Parun.Codec.Question where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Reply as Reply
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Question as Question

codec :: Codec.Codec Question.Question
codec =
  Fields.object $
    Question.MkQuestion
      <$> Fields.required "seat" PlayerId.codec Question.seat
      <*> Fields.required "kind" Common.text Question.kind
      <*> Fields.required "offer" Reply.codec Question.offer
      <*> Fields.defaulted "for" Nothing (Common.maybe PlayerId.codec) Question.for
      <*> Fields.optional "withdraw" Reply.codec Question.withdraw
