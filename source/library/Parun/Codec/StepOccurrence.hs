{-# LANGUAGE Safe #-}

module Parun.Codec.StepOccurrence where

import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StepOccurrence as StepOccurrence

-- | A bare object keyed by the record's field names. Runtime-only, as
-- Parun.Codec.Expiry is.
codec :: Codec.Codec StepOccurrence.StepOccurrence
codec =
  Fields.object $
    StepOccurrence.MkStepOccurrence
      <$> Fields.required "turn" Common.natural StepOccurrence.turn
      <*> Fields.required "begun" Common.natural StepOccurrence.begun
