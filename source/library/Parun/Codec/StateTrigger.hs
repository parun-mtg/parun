{-# LANGUAGE Safe #-}

module Parun.Codec.StateTrigger where

import qualified Parun.Codec.ActingPermanent as ActingPermanent
import qualified Parun.Codec.Condition as Condition
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActingPermanent as ActingPermanent.Type
import qualified Parun.Types.StateTrigger as StateTrigger

-- | A bare object keyed by the record's field names. The source writes no key
-- (StateTrigger.ofSelf).
codec :: Codec.Codec StateTrigger.StateTrigger
codec =
  Fields.object $
    StateTrigger.MkStateTrigger
      <$> Fields.defaulted "subject" ActingPermanent.Type.Self ActingPermanent.codec StateTrigger.subject
      <*> Fields.required "condition" Condition.codec StateTrigger.condition
