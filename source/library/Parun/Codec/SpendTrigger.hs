{-# LANGUAGE Safe #-}

module Parun.Codec.SpendTrigger where

import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Expiry as Expiry
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SpendTrigger as SpendTrigger

-- | Game state, so every key is required, Parun.Codec.ManaUnit's reason, but
-- for "activations", "spender" and "expiry", written only when set as that
-- codec's exceptions are.
codec :: Codec.Codec SpendTrigger.SpendTrigger
codec =
  Fields.object $
    SpendTrigger.MkSpendTrigger
      <$> Fields.required "casts" (Filter.codec Keyword.codec) SpendTrigger.casts
      <*> Fields.defaulted "activations" False Common.boolean SpendTrigger.activations
      <*> Fields.defaulted "spender" PlayerRelation.AnyPlayer PlayerRelation.codec SpendTrigger.spender
      <*> Fields.required "ability" (TriggeredAbility.codec Card.codec (GrantedAbility.codec Card.codec)) SpendTrigger.ability
      <*> Fields.required "source" ObjectId.codec SpendTrigger.source
      <*> Fields.required "controller" PlayerId.codec SpendTrigger.controller
      <*> Fields.defaulted "expiry" Nothing (Common.maybe Expiry.codec) SpendTrigger.expiry
