{-# LANGUAGE Safe #-}

module Parun.Codec.DiscardTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.DiscardTrigger as DiscardTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.DiscardSubject as DiscardSubject
import qualified Parun.Types.DiscardTrigger as DiscardTrigger
import qualified Parun.Types.DiscardWay as DiscardWay
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let youAnything = PlayerActsOn.MkPlayerActsOn PlayerRelation.You (Filter.And [])
   in Spec.describe s "Parun.Codec.DiscardTrigger" $ do
        -- Bartered Cow: any discard of the card itself, so no defaulted key.
        Spec.it s "the defaults write no key" $
          CommonSpec.assertCodec
            s
            DiscardTrigger.codec
            (DiscardTrigger.MkDiscardTrigger DiscardSubject.Self DiscardWay.AnyDiscard Batching.EachOccurrence TriggerFrequency.EveryTime)
            " {\"subject\":{\"type\":\"Self\"}} "
        -- Prickly Marmoset's "whenever you cycle a card".
        Spec.it s "Cycled writes its key" $
          CommonSpec.assertCodec
            s
            DiscardTrigger.codec
            (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder youAnything) DiscardWay.Cycled Batching.EachOccurrence TriggerFrequency.EveryTime)
            " {\"subject\":{\"type\":\"Discarder\",\"value\":{\"player\":\"You\",\"filter\":{\"type\":\"And\",\"value\":[]}}},\"way\":\"Cycled\"} "
        -- Magmakin Artillerist's "whenever you discard one or more cards".
        Spec.it s "OneOrMore writes its key" $
          CommonSpec.assertCodec
            s
            DiscardTrigger.codec
            (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder youAnything) DiscardWay.AnyDiscard Batching.OneOrMore TriggerFrequency.EveryTime)
            " {\"subject\":{\"type\":\"Discarder\",\"value\":{\"player\":\"You\",\"filter\":{\"type\":\"And\",\"value\":[]}}},\"batching\":\"OneOrMore\"} "
        -- Rielle, the Everwise's "for the first time each turn".
        Spec.it s "FirstTimeEachTurn writes its key" $
          CommonSpec.assertCodec
            s
            DiscardTrigger.codec
            (DiscardTrigger.MkDiscardTrigger (DiscardSubject.Discarder youAnything) DiscardWay.AnyDiscard Batching.OneOrMore TriggerFrequency.FirstTimeEachTurn)
            " {\"subject\":{\"type\":\"Discarder\",\"value\":{\"player\":\"You\",\"filter\":{\"type\":\"And\",\"value\":[]}}},\"batching\":\"OneOrMore\",\"frequency\":\"FirstTimeEachTurn\"} "
        Spec.it s "has a schema" $ CommonSpec.assertHasSchema s DiscardTrigger.codec
