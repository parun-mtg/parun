{-# LANGUAGE Safe #-}

module Parun.Codec.AttackLimitUnless where

import qualified Parun.Codec.AttackLimitScope as AttackLimitScope
import qualified Parun.Codec.Condition as Condition
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AttackLimitUnless as AttackLimitUnless

-- | Parun.Codec.LimitUnless's shape with one more key: "limit" and not
-- "affected", because a bound names no creature. "defenders" defaults to
-- absent, which is CR 802.3a's whole declaration.
codec :: Codec.Codec AttackLimitUnless.AttackLimitUnless
codec =
  Fields.object $
    AttackLimitUnless.MkAttackLimitUnless
      <$> Fields.required "limit" Common.natural AttackLimitUnless.limit
      <*> Fields.defaulted "defenders" Nothing (Common.maybe AttackLimitScope.codec) AttackLimitUnless.defenders
      <*> Fields.defaulted "unless" Nothing (Common.maybe Condition.codec) AttackLimitUnless.unless
