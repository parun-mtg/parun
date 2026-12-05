{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.LifeTrigger where

import qualified Data.Text as Text
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.LifeDirection as LifeDirection
import qualified Parun.Codec.LifeLossCause as LifeLossCause
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as BatchingType
import qualified Parun.Types.LifeDirection as LifeDirectionType
import qualified Parun.Types.LifeLossCause as LifeLossCauseType
import qualified Parun.Types.LifeTrigger as LifeTrigger
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequencyType
import qualified Parun.Types.TurnScope as TurnScopeType

-- | A bare object keyed by the record's field names. @Relative AnyPlayer@, EachOccurrence,
-- EveryTime and a Nothing amount or cause write no key.
--
-- Unprinted: a cause other than ByPayment, or any cause on a gain. It is
-- refused, and Parun.Codec.LifeTriggerSpec's "rejects" cases prove it.
codec :: Codec.Codec LifeTrigger.LifeTrigger
codec = Fields.objectWith causeIsPrinted $ do
  direction <- Fields.required "direction" LifeDirection.codec LifeTrigger.direction
  player <- Fields.required "player" PlayerRelation.codec LifeTrigger.player
  scope <- Fields.defaulted "scope" (TurnScopeType.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) TurnScope.codec LifeTrigger.scope
  batching <- Fields.defaulted "batching" BatchingType.EachOccurrence Batching.codec LifeTrigger.batching
  frequency <- Fields.defaulted "frequency" TriggerFrequencyType.EveryTime TriggerFrequency.codec LifeTrigger.frequency
  exactly <- Fields.defaulted "exactly" Nothing (Common.maybe Common.natural) LifeTrigger.exactly
  whichCause <- Fields.defaulted "whichCause" Nothing (Common.maybe LifeLossCause.codec) LifeTrigger.whichCause
  pure
    LifeTrigger.MkLifeTrigger
      { LifeTrigger.direction = direction,
        LifeTrigger.player = player,
        LifeTrigger.scope = scope,
        LifeTrigger.batching = batching,
        LifeTrigger.frequency = frequency,
        LifeTrigger.exactly = exactly,
        LifeTrigger.whichCause = whichCause
      }

causeIsPrinted :: LifeTrigger.LifeTrigger -> Either Text.Text LifeTrigger.LifeTrigger
causeIsPrinted trigger = case (LifeTrigger.direction trigger, LifeTrigger.whichCause trigger) of
  (_, Nothing) -> Right trigger
  (LifeDirectionType.Lost, Just LifeLossCauseType.ByPayment) -> Right trigger
  _ -> Left (Text.pack "LifeTrigger: a cause other than ByPayment, or a cause on a gain, is unprinted and not supported")
