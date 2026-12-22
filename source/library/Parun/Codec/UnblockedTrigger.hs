{-# LANGUAGE Safe #-}

module Parun.Codec.UnblockedTrigger where

import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger

-- | A bare object keyed by the record's field names. Every key has a default,
-- so the source's own "attacks and isn't blocked" writes none.
codec :: Codec.Codec UnblockedTrigger.UnblockedTrigger
codec =
  Fields.object $
    UnblockedTrigger.MkUnblockedTrigger
      <$> Fields.defaulted "creature" (UnblockedTrigger.creature UnblockedTrigger.defaultValue) (Filter.codec Keyword.codec) UnblockedTrigger.creature
      <*> Fields.defaulted "batching" (UnblockedTrigger.batching UnblockedTrigger.defaultValue) Batching.codec UnblockedTrigger.batching
