{-# LANGUAGE ApplicativeDo #-}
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
codec = Fields.object $ do
  subject <- Fields.defaulted "subject" ActingPermanent.Type.Self ActingPermanent.codec StateTrigger.subject
  condition <- Fields.required "condition" Condition.codec StateTrigger.condition
  pure
    StateTrigger.MkStateTrigger
      { StateTrigger.subject = subject,
        StateTrigger.condition = condition
      }
