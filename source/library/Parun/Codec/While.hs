{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.While where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.WhileLimit as WhileLimit
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.While as While
import qualified Parun.Types.WhileLimit as WhileLimit

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be.
codec :: Codec.Codec While.While
codec = Fields.object $ do
  player <- Fields.required "player" PlayerId.codec While.player
  condition <- Fields.required "condition" Condition.codec While.condition
  unbegun <- Fields.defaulted "unbegun" Nothing (Common.maybe ObjectId.codec) While.unbegun
  limit <- Fields.defaulted "limit" WhileLimit.Unlimited WhileLimit.codec While.limit
  pure While.MkWhile {While.player = player, While.condition = condition, While.unbegun = unbegun, While.limit = limit}
