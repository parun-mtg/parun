{-# LANGUAGE Safe #-}

module Parun.Codec.ThrownBeside where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.Codec.ThrowResult as ThrowResult
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ThrownBeside as ThrownBeside

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec ThrownBeside.ThrownBeside
codec =
  Fields.object $
    ThrownBeside.MkThrownBeside
      <$> Fields.required "thrower" PlayerId.codec ThrownBeside.thrower
      <*> Fields.required "results" (Common.list (Common.tuple (Common.maybe Recipient.codec) ThrowResult.codec)) ThrownBeside.results
