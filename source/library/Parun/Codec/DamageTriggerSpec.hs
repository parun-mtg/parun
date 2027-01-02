{-# LANGUAGE Safe #-}

module Parun.Codec.DamageTriggerSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.DamageTrigger as DamageTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DamageRecipient as DamageRecipient
import qualified Parun.Types.DamageTrigger as DamageTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.DamageTrigger" $ do
  -- Spirit Link's host: any kind, any recipient, so no defaulted key.
  Spec.it s "the defaults write no key" $
    CommonSpec.assertCodec
      s
      DamageTrigger.codec
      (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing Set.empty Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
      " {\"actor\":{\"type\":\"Self\"}} "
  -- Garruk's Harbinger's "combat damage to a player or planeswalker".
  Spec.it s "a kind and recipients write their keys" $
    CommonSpec.assertCodec
      s
      DamageTrigger.codec
      (DamageTrigger.MkDamageTrigger ActingPermanent.Self (Just DamageKind.Combat) (Set.fromList [DamageRecipient.Player (PlayerRef.Relative PlayerRelation.AnyPlayer), DamageRecipient.Permanent CardType.Planeswalker (Filter.And [])]) Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
      " {\"actor\":{\"type\":\"Self\"},\"kind\":\"Combat\",\"recipients\":[{\"type\":\"Player\",\"value\":{\"type\":\"Relative\",\"value\":\"AnyPlayer\"}},{\"type\":\"Permanent\",\"value\":{\"cardType\":\"Planeswalker\"}}]} "
  -- Spinneret and Spiderling's "deals 4 or more damage".
  Spec.it s "a floor writes its key" $
    CommonSpec.assertCodec
      s
      DamageTrigger.codec
      (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing Set.empty Comparison.AtLeast 4 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
      " {\"actor\":{\"type\":\"Self\"},\"amount\":4} "
  -- Ghyrson Starn, Kelermorph's "deals exactly 1 damage".
  Spec.it s "an exact amount writes its comparison" $
    CommonSpec.assertCodec
      s
      DamageTrigger.codec
      (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing Set.empty Comparison.Exactly 1 False TriggerFrequency.EveryTime Batching.EachOccurrence False False)
      " {\"actor\":{\"type\":\"Self\"},\"amount\":1,\"comparison\":\"Exactly\"} "
  -- Matoc, Lavamancer's "at least one permanent or player was dealt exactly 2".
  Spec.it s "an amount asked of each recipient writes its key" $
    CommonSpec.assertCodec
      s
      DamageTrigger.codec
      (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing Set.empty Comparison.Exactly 2 True TriggerFrequency.EveryTime Batching.EachOccurrence False False)
      " {\"actor\":{\"type\":\"Self\"},\"amount\":2,\"comparison\":\"Exactly\",\"perRecipient\":true} "
  -- Stensia's "for the first time each turn".
  Spec.it s "a frequency writes its key" $
    CommonSpec.assertCodec
      s
      DamageTrigger.codec
      (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing Set.empty Comparison.AtLeast 0 False TriggerFrequency.FirstTimeEachTurn Batching.EachOccurrence False False)
      " {\"actor\":{\"type\":\"Self\"},\"frequency\":\"FirstTimeEachTurn\"} "
  -- Briarbridge Patrol's "to one or more creatures".
  Spec.it s "a batching writes its key" $
    CommonSpec.assertCodec
      s
      DamageTrigger.codec
      (DamageTrigger.MkDamageTrigger ActingPermanent.Self Nothing (Set.singleton (DamageRecipient.Permanent CardType.Creature (Filter.And []))) Comparison.AtLeast 0 False TriggerFrequency.EveryTime Batching.OneOrMore False False)
      " {\"actor\":{\"type\":\"Self\"},\"batching\":\"OneOrMore\",\"recipients\":[{\"type\":\"Permanent\",\"value\":{\"cardType\":\"Creature\"}}]} "
