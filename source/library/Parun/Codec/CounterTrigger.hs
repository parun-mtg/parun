{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.CounterTrigger where

import qualified Parun.Codec.CounterGrouping as CounterGrouping
import qualified Parun.Codec.CounterHolder as CounterHolder
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.CounterMotion as CounterMotion
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.Codec.WhichCounters as WhichCountersCodec
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CounterGrouping as CounterGroupingType
import qualified Parun.Types.CounterHolder as CounterHolderType
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Keyword as KeywordType
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKindType
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequencyType
import qualified Parun.Types.TurnScope as TurnScopeType
import qualified Parun.Types.WhichCounters as WhichCounters

-- | A bare object keyed by the record's field names. Self, no threshold and
-- EachPermanent, EveryTime and @Relative AnyPlayer@ write no key.
codec :: Codec.Codec CounterTrigger.CounterTrigger
codec = Fields.object $ do
  kind <- Fields.required "kind" kindCodec CounterTrigger.kind
  motion <- Fields.required "motion" CounterMotion.codec CounterTrigger.motion
  holder <- Fields.defaulted "holder" CounterHolderType.Self CounterHolder.codec CounterTrigger.holder
  threshold <- Fields.defaulted "threshold" Nothing (Common.maybe Common.natural) CounterTrigger.threshold
  grouping <- Fields.defaulted "grouping" CounterGroupingType.EachPermanent CounterGrouping.codec CounterTrigger.grouping
  frequency <- Fields.defaulted "frequency" TriggerFrequencyType.EveryTime TriggerFrequency.codec CounterTrigger.frequency
  scope <- Fields.defaulted "scope" (TurnScopeType.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)) TurnScope.codec CounterTrigger.scope
  pure
    CounterTrigger.MkCounterTrigger
      { CounterTrigger.kind = kind,
        CounterTrigger.motion = motion,
        CounterTrigger.holder = holder,
        CounterTrigger.threshold = threshold,
        CounterTrigger.grouping = grouping,
        CounterTrigger.frequency = frequency,
        CounterTrigger.scope = scope
      }

-- | Parun.Codec.WhichCounters' two tags, plus "OfPlayerKind" for the Left.
kindCodec :: Codec.Codec (Either PlayerCounterKindType.PlayerCounterKind (WhichCounters.WhichCounters KeywordType.Keyword))
kindCodec =
  Arm.tagged
    kindTagOf
    [ Arm.payload "OfKind" (CounterKind.codec Keyword.codec) (Right . WhichCounters.OfKind) (\x -> case x of Right (WhichCounters.OfKind y) -> Just y; _ -> Nothing),
      Arm.nullary "OfAnyKind" (Right WhichCounters.OfAnyKind),
      Arm.payload "OfPlayerKind" PlayerCounterKind.codec Left (\x -> case x of Left y -> Just y; Right _ -> Nothing)
    ]

kindTagOf :: Either PlayerCounterKindType.PlayerCounterKind (WhichCounters.WhichCounters keyword) -> String
kindTagOf = either (const "OfPlayerKind") WhichCountersCodec.tagOf
