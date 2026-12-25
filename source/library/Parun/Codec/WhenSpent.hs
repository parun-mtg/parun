{-# LANGUAGE Safe #-}

module Parun.Codec.WhenSpent where

import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.WhenSpent as WhenSpent

-- | "casts" and "ability" required: every printing names the spells it watches,
-- and the ability is the whole point. The others default to the commoner
-- wording, "when that mana is spent to cast".
codec :: Codec.Codec WhenSpent.WhenSpent
codec =
  Fields.object $
    WhenSpent.MkWhenSpent
      <$> Fields.required "casts" (Filter.codec Keyword.codec) WhenSpent.casts
      <*> Fields.defaulted "activations" False Common.boolean WhenSpent.activations
      <*> Fields.defaulted "spender" PlayerRelation.AnyPlayer PlayerRelation.codec WhenSpent.spender
      <*> Fields.required "ability" AbilityName.codec WhenSpent.ability
      <*> Fields.defaulted "duration" Nothing (Common.maybe Duration.codec) WhenSpent.duration
