{-# LANGUAGE Safe #-}

module Parun.Codec.DieResult where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.RollCause as RollCause
import qualified Parun.Codec.RollReading as RollReading
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DieResult as DieResult
import qualified Parun.Types.RollReading as RollReading.Type

-- | A bare object keyed by the record's field names, the roller written with
-- whichever codec its parameter takes. The reading defaults to the result.
codec :: (Typeable.Typeable player) => Codec.Codec player -> Codec.Codec (DieResult.DieResult player)
codec player =
  Fields.object $
    DieResult.MkDieResult
      <$> Fields.required "roller" player DieResult.roller
      <*> Fields.required "sides" Common.natural DieResult.sides
      <*> Fields.required "result" Common.natural DieResult.result
      <*> Fields.defaulted "reading" RollReading.Type.FinalResult RollReading.codec DieResult.reading
      <*> Fields.defaulted "nth" Nothing (Common.maybe Common.natural) DieResult.nth
      <*> Fields.defaulted "cause" Nothing (Common.maybe RollCause.codec) DieResult.cause
