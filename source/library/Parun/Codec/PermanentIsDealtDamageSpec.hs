{-# LANGUAGE Safe #-}

module Parun.Codec.PermanentIsDealtDamageSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.DealtDamage as DealtDamage
import qualified Parun.Types.PermanentIsDealtDamage as PermanentIsDealtDamage
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PermanentIsDealtDamage" $ do
  Spec.it s "the batch reading omits batching" $
    CommonSpec.assertCodec
      s
      PermanentIsDealtDamage.codec
      (PermanentIsDealtDamage.MkPermanentIsDealtDamage {PermanentIsDealtDamage.dealt = DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing, PermanentIsDealtDamage.batching = Batching.OneOrMore, PermanentIsDealtDamage.wholeBatch = False, PermanentIsDealtDamage.excess = False, PermanentIsDealtDamage.atLeast = 0, PermanentIsDealtDamage.frequency = TriggerFrequency.EveryTime})
      " {\"dealt\":{\"recipient\":{\"type\":\"Self\"}}} "
  Spec.it s "the per-source reading" $
    CommonSpec.assertCodec
      s
      PermanentIsDealtDamage.codec
      (PermanentIsDealtDamage.MkPermanentIsDealtDamage {PermanentIsDealtDamage.dealt = DealtDamage.MkDealtDamage ActingPermanent.Self (Just DamageKind.Combat) Nothing, PermanentIsDealtDamage.batching = Batching.EachOccurrence, PermanentIsDealtDamage.wholeBatch = False, PermanentIsDealtDamage.excess = False, PermanentIsDealtDamage.atLeast = 0, PermanentIsDealtDamage.frequency = TriggerFrequency.EveryTime})
      " {\"dealt\":{\"recipient\":{\"type\":\"Self\"},\"kind\":\"Combat\"},\"batching\":\"EachOccurrence\"} "
  Spec.it s "the excess reading" $
    CommonSpec.assertCodec
      s
      PermanentIsDealtDamage.codec
      (PermanentIsDealtDamage.MkPermanentIsDealtDamage {PermanentIsDealtDamage.dealt = DealtDamage.MkDealtDamage ActingPermanent.Self (Just DamageKind.Noncombat) Nothing, PermanentIsDealtDamage.batching = Batching.OneOrMore, PermanentIsDealtDamage.wholeBatch = False, PermanentIsDealtDamage.excess = True, PermanentIsDealtDamage.atLeast = 0, PermanentIsDealtDamage.frequency = TriggerFrequency.EveryTime})
      " {\"dealt\":{\"recipient\":{\"type\":\"Self\"},\"kind\":\"Noncombat\"},\"excess\":true} "
  Spec.it s "the whole-batch reading" $
    CommonSpec.assertCodec
      s
      PermanentIsDealtDamage.codec
      (PermanentIsDealtDamage.MkPermanentIsDealtDamage {PermanentIsDealtDamage.dealt = DealtDamage.MkDealtDamage ActingPermanent.Self (Just DamageKind.Noncombat) Nothing, PermanentIsDealtDamage.batching = Batching.OneOrMore, PermanentIsDealtDamage.wholeBatch = True, PermanentIsDealtDamage.excess = True, PermanentIsDealtDamage.atLeast = 0, PermanentIsDealtDamage.frequency = TriggerFrequency.EveryTime})
      " {\"dealt\":{\"recipient\":{\"type\":\"Self\"},\"kind\":\"Noncombat\"},\"wholeBatch\":true,\"excess\":true} "
  Spec.it s "the floor" $
    CommonSpec.assertCodec
      s
      PermanentIsDealtDamage.codec
      (PermanentIsDealtDamage.MkPermanentIsDealtDamage {PermanentIsDealtDamage.dealt = DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing, PermanentIsDealtDamage.batching = Batching.OneOrMore, PermanentIsDealtDamage.wholeBatch = False, PermanentIsDealtDamage.excess = False, PermanentIsDealtDamage.atLeast = 3, PermanentIsDealtDamage.frequency = TriggerFrequency.EveryTime})
      " {\"dealt\":{\"recipient\":{\"type\":\"Self\"}},\"atLeast\":3} "
  Spec.it s "the first time each turn" $
    CommonSpec.assertCodec
      s
      PermanentIsDealtDamage.codec
      (PermanentIsDealtDamage.MkPermanentIsDealtDamage {PermanentIsDealtDamage.dealt = DealtDamage.MkDealtDamage ActingPermanent.Self Nothing Nothing, PermanentIsDealtDamage.batching = Batching.OneOrMore, PermanentIsDealtDamage.wholeBatch = False, PermanentIsDealtDamage.excess = False, PermanentIsDealtDamage.atLeast = 0, PermanentIsDealtDamage.frequency = TriggerFrequency.FirstTimeEachTurn})
      " {\"dealt\":{\"recipient\":{\"type\":\"Self\"}},\"frequency\":\"FirstTimeEachTurn\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s PermanentIsDealtDamage.codec
