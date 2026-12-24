{-# LANGUAGE Safe #-}

module Parun.Codec.LoopPool where

import qualified Parun.Codec.CounterCause as CounterCause
import qualified Parun.Codec.CounterKind as CounterKind
import qualified Parun.Codec.DamageEvent as DamageEvent
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.LifeLossCause as LifeLossCause
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Recipient as Recipient
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.LoopPool as LoopPool

-- | Runtime-only.
codec :: Codec.Codec LoopPool.LoopPool
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Losses" (Common.tuple LifeLossCause.codec (Common.naturalMap PlayerId.codec (Common.seq Common.natural))) (uncurry LoopPool.Losses) (\x -> case x of LoopPool.Losses y z -> Just (y, z); _ -> Nothing),
      Arm.payload "Gains" (Common.naturalMap PlayerId.codec (Common.seq Common.natural)) LoopPool.Gains (\x -> case x of LoopPool.Gains y -> Just y; _ -> Nothing),
      Arm.payload "Damage" (Common.seq DamageEvent.codec) LoopPool.Damage (\x -> case x of LoopPool.Damage y -> Just y; _ -> Nothing),
      Arm.payload "Counters" (Common.seq (Common.tuple ObjectId.codec (Common.keyedList (Common.keyValue CounterCause.codec (Common.multiset (CounterKind.codec Keyword.codec)))))) LoopPool.Counters (\x -> case x of LoopPool.Counters y -> Just y; _ -> Nothing),
      Arm.payload "Losers" (Common.set PlayerId.codec) LoopPool.Losers (\x -> case x of LoopPool.Losers y -> Just y; _ -> Nothing),
      Arm.payload "Attachments" (Common.seq (Common.tuple ObjectId.codec Recipient.codec)) LoopPool.Attachments (\x -> case x of LoopPool.Attachments y -> Just y; _ -> Nothing)
    ]

tagOf :: LoopPool.LoopPool -> String
tagOf x = case x of
  LoopPool.Losses {} -> "Losses"
  LoopPool.Gains {} -> "Gains"
  LoopPool.Damage {} -> "Damage"
  LoopPool.Counters {} -> "Counters"
  LoopPool.Losers {} -> "Losers"
  LoopPool.Attachments {} -> "Attachments"
