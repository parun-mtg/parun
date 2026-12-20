{-# LANGUAGE ApplicativeDo #-}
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
codec = Fields.object $ do
  duration <- Fields.required "duration" Duration.codec WaiveRule.duration
  affected <- Fields.required "affected" (Filter.codec Keyword.codec) WaiveRule.affected
  waives <- Fields.required "waives" RuleWaiver.codec WaiveRule.waives
  while <- Fields.optional "while" Condition.codec WaiveRule.while
  pure
    WaiveRule.MkWaiveRule
      { WaiveRule.duration = duration,
        WaiveRule.affected = affected,
        WaiveRule.waives = waives,
        WaiveRule.while = while
      }
