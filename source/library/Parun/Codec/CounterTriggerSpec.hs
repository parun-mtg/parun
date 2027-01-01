{-# LANGUAGE Safe #-}

module Parun.Codec.CounterTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterTrigger as CounterTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CounterGrouping as CounterGrouping
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.CounterTrigger as CounterTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerFrequency as TriggerFrequency
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.WhichCounters as WhichCounters

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterTrigger" $ do
  -- Chandra, Fire Artisan: any loyalty removal from itself, so no defaulted key.
  Spec.it s "the defaults write no key" $
    CommonSpec.assertCodec
      s
      CounterTrigger.codec
      (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Loyalty)) (CounterMotion.Removed Nothing) CounterHolder.Self Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      " {\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Loyalty\"}},\"motion\":{\"type\":\"Removed\"}} "
  -- CR 715.2b's chapter III.
  Spec.it s "a threshold writes its key" $
    CommonSpec.assertCodec
      s
      CounterTrigger.codec
      (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.Lore)) (CounterMotion.Put PlayerRelation.AnyPlayer) CounterHolder.Self (Just 3) CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      " {\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"Lore\"}},\"motion\":{\"type\":\"Put\",\"value\":\"AnyPlayer\"},\"threshold\":3} "
  -- Cloaked Cadet's "one or more +1/+1 counters are put on one or more
  -- creatures".
  Spec.it s "a holder and a grouping write their keys" $
    CommonSpec.assertCodec
      s
      CounterTrigger.codec
      (CounterTrigger.MkCounterTrigger (Right (WhichCounters.OfKind CounterKind.PlusOnePlusOne)) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.HasCardType CardType.Creature) Nothing) Nothing CounterGrouping.EachBatch TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      " {\"kind\":{\"type\":\"OfKind\",\"value\":{\"type\":\"PlusOnePlusOne\"}},\"motion\":{\"type\":\"Put\",\"value\":\"AnyPlayer\"},\"holder\":{\"type\":\"Permanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"grouping\":\"EachBatch\"} "
  -- The Great Goblin's "one or more counters", of no kind.
  Spec.it s "any kind writes its tag" $
    CommonSpec.assertCodec
      s
      CounterTrigger.codec
      (CounterTrigger.MkCounterTrigger (Right WhichCounters.OfAnyKind) (CounterMotion.Put PlayerRelation.You) (CounterHolder.Permanent (Filter.HasSubtype (Subtype.Listed ListedSubtype.Army)) Nothing) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      " {\"kind\":{\"type\":\"OfAnyKind\"},\"motion\":{\"type\":\"Put\",\"value\":\"You\"},\"holder\":{\"type\":\"Permanent\",\"value\":{\"type\":\"HasSubtype\",\"value\":\"Army\"}}} "
  -- Stalwart Successor's "the first time counters have been put on that
  -- creature this turn".
  Spec.it s "a frequency writes its key" $
    CommonSpec.assertCodec
      s
      CounterTrigger.codec
      (CounterTrigger.MkCounterTrigger (Right WhichCounters.OfAnyKind) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.HasCardType CardType.Creature) Nothing) Nothing CounterGrouping.EachPermanent TriggerFrequency.FirstTimeEachTurn (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      " {\"kind\":{\"type\":\"OfAnyKind\"},\"motion\":{\"type\":\"Put\",\"value\":\"AnyPlayer\"},\"holder\":{\"type\":\"Permanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"frequency\":\"FirstTimeEachTurn\"} "
  -- Fabrication Module's "you get one or more {E}".
  Spec.it s "a player's kind writes its tag" $
    CommonSpec.assertCodec
      s
      CounterTrigger.codec
      (CounterTrigger.MkCounterTrigger (Left PlayerCounterKind.Energy) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Or []) (Just PlayerRelation.You)) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)))
      " {\"kind\":{\"type\":\"OfPlayerKind\",\"value\":\"Energy\"},\"motion\":{\"type\":\"Put\",\"value\":\"AnyPlayer\"},\"holder\":{\"type\":\"PermanentOrPlayer\",\"value\":{\"permanent\":{\"type\":\"Or\",\"value\":[]},\"player\":\"You\"}}} "
  -- Brotherhood Scribe's "during your turn".
  Spec.it s "a scope writes its key" $
    CommonSpec.assertCodec
      s
      CounterTrigger.codec
      (CounterTrigger.MkCounterTrigger (Left PlayerCounterKind.Energy) (CounterMotion.Put PlayerRelation.AnyPlayer) (CounterHolder.Permanent (Filter.Or []) (Just PlayerRelation.You)) Nothing CounterGrouping.EachPermanent TriggerFrequency.EveryTime (TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.You)))
      " {\"kind\":{\"type\":\"OfPlayerKind\",\"value\":\"Energy\"},\"motion\":{\"type\":\"Put\",\"value\":\"AnyPlayer\"},\"holder\":{\"type\":\"PermanentOrPlayer\",\"value\":{\"permanent\":{\"type\":\"Or\",\"value\":[]},\"player\":\"You\"}},\"scope\":{\"type\":\"PlayersTurn\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}} "
