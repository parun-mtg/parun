{-# LANGUAGE Safe #-}

module Parun.Codec.CountersOnThis where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CostAmount as CostAmount
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CountersOnThis as CountersOnThis

-- | The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (CountersOnThis.CountersOnThis keyword)
codec keywordCodec =
  Fields.object $
    CountersOnThis.MkCountersOnThis
      <$> Fields.required "kind" (CounterKind.codec keywordCodec) CountersOnThis.kind
      <*> Fields.required "count" CostAmount.codec CountersOnThis.count
      <*> Fields.defaulted "holder" Nothing (Common.maybe SlotName.codec) CountersOnThis.holder
