{-# LANGUAGE Safe #-}

module Parun.Codec.LimitUnless where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Comparison as Comparison
import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Comparison as Comparison.Type
import qualified Parun.Types.LimitUnless as LimitUnless

-- | "limit" and not "affected", because a bound names no blocker: the key set
-- tells a reader of the card file which shape it is without the tag.
--
-- "comparison" defaults to AtMost, "attackers" to absent, the WHOLE
-- declaration, and "counting" to absent, every creature blocking.
codec :: Codec.Codec LimitUnless.LimitUnless
codec =
  Fields.object $
    LimitUnless.MkLimitUnless
      <$> Fields.required "limit" Quantity.codec LimitUnless.limit
      <*> Fields.defaulted "comparison" Comparison.Type.AtMost Comparison.codec LimitUnless.comparison
      <*> Fields.defaulted "attackers" Nothing (Common.maybe Affected.codec) LimitUnless.attackers
      <*> Fields.defaulted "counting" Nothing (Common.maybe Affected.codec) LimitUnless.counting
      <*> Fields.defaulted "unless" Nothing (Common.maybe Condition.codec) LimitUnless.unless
