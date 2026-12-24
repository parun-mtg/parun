{-# LANGUAGE Safe #-}

module Parun.Codec.EntersTriggerSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.EntersTrigger as EntersTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EntersTrigger as EntersTrigger
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Zone as Zone

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntersTrigger" $ do
  Spec.it s "writes no key for the defaults" $
    CommonSpec.assertCodec s EntersTrigger.codec EntersTrigger.defaultValue " {} "
  Spec.it s "round-trips a Matching permanent" $
    CommonSpec.assertCodec
      s
      EntersTrigger.codec
      (EntersTrigger.matching (Filter.HasCardType CardType.Land))
      " {\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  Spec.it s "round-trips every field" $
    CommonSpec.assertCodec
      s
      EntersTrigger.codec
      (EntersTrigger.MkEntersTrigger (ActingPermanent.Matching (Filter.HasCardType CardType.Creature)) Batching.OneOrMore (Set.singleton Zone.Stack) True)
      " {\"batching\":\"OneOrMore\",\"excluding\":[\"Stack\"],\"permanent\":{\"type\":\"Matching\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}},\"transformed\":true} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s EntersTrigger.codec
