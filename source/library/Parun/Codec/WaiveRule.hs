{-# LANGUAGE Safe #-}

module Parun.Codec.WaiveRule where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.RuleWaiver as RuleWaiver
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.WaiveRule as WaiveRule

-- | Parun.Types.Effect's WaiveRule arm.
codec :: Codec.Codec WaiveRule.WaiveRule
codec =
  Fields.object $
    WaiveRule.MkWaiveRule
      <$> Fields.required "duration" Duration.codec WaiveRule.duration
      <*> Fields.required "affected" (Filter.codec Keyword.codec) WaiveRule.affected
      <*> Fields.required "waives" RuleWaiver.codec WaiveRule.waives
      <*> Fields.optional "while" Condition.codec WaiveRule.while
