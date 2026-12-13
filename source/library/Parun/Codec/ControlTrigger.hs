{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ControlTrigger where

import qualified Data.Text as Text
import qualified Parun.Codec.ControlDirection as ControlDirection
import qualified Parun.Codec.ControlSubject as ControlSubject
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ControlDirection as ControlDirectionType
import qualified Parun.Types.ControlSubject as ControlSubjectType
import qualified Parun.Types.ControlTrigger as ControlTrigger

-- | A bare object keyed by the record's field names.
--
-- Unprinted: a Gains direction over any subject but Self ("when you gain
-- control of a permanent from an opponent"). It is refused, and
-- Parun.Codec.ControlTriggerSpec's "rejects" case proves it.
codec :: Codec.Codec ControlTrigger.ControlTrigger
codec = Fields.objectWith gainIsPrinted $ do
  direction <- Fields.required "direction" ControlDirection.codec ControlTrigger.direction
  subject <- Fields.required "subject" ControlSubject.codec ControlTrigger.subject
  pure
    ControlTrigger.MkControlTrigger
      { ControlTrigger.direction = direction,
        ControlTrigger.subject = subject
      }

gainIsPrinted :: ControlTrigger.ControlTrigger -> Either Text.Text ControlTrigger.ControlTrigger
gainIsPrinted trigger = case (ControlTrigger.direction trigger, ControlTrigger.subject trigger) of
  (ControlDirectionType.Loses, _) -> Right trigger
  (ControlDirectionType.Gains, ControlSubjectType.Self) -> Right trigger
  _ -> Left (Text.pack "ControlTrigger: a Gains direction over a subject other than Self is unprinted and not supported")
