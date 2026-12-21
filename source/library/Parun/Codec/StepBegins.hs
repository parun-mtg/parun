{-# LANGUAGE Safe #-}

module Parun.Codec.StepBegins where

import qualified Parun.Codec.Phase as Phase
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.StepBegins as StepBegins

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. Phase and scope are required: an unscoped
-- trigger is a different card, not a defaulted one. The @ordinal@ is defaulted
-- to absent, which is what every card that names its step rather than counting
-- occurrences says.
codec :: Codec.Codec StepBegins.StepBegins
codec =
  Fields.object $
    StepBegins.MkStepBegins
      <$> Fields.required "phase" Phase.codec StepBegins.phase
      <*> Fields.defaulted "ordinal" Nothing (Common.maybe Common.natural) StepBegins.ordinal
      <*> Fields.required "scope" TurnScope.codec StepBegins.scope
