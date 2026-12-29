{-# LANGUAGE Safe #-}

module Parun.Codec.CounterRestriction where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.CounterAct as CounterAct
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterAct as CounterAct
import qualified Parun.Types.CounterRestriction as CounterRestriction

-- | An untagged object, like Parun.Codec.EntryRestriction's.
--
-- "affected" is REQUIRED, since a missing affected set has no defensible
-- default. A missing "kind" is Nothing, a prohibition naming no kind
-- (Solemnity), and a missing "act" is Put.
codec :: Codec.Codec CounterRestriction.CounterRestriction
codec =
  Fields.object $
    CounterRestriction.MkCounterRestriction
      <$> Fields.defaulted "act" CounterAct.Put CounterAct.codec CounterRestriction.act
      <*> Fields.required "affected" Affected.codec CounterRestriction.affected
      <*> Fields.defaulted "kind" Nothing (Common.maybe (CounterKind.codec Keyword.codec)) CounterRestriction.kind
