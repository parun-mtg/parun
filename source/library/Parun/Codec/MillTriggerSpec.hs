{-# LANGUAGE Safe #-}

module Parun.Codec.MillTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.MillTrigger as MillTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.MillTrigger as MillTrigger
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.MillTrigger" $ do
  -- Infesting Radroach's "whenever an opponent mills a nonland card".
  Spec.it s "a player writes its key, and EachOccurrence none" $
    CommonSpec.assertCodec
      s
      MillTrigger.codec
      (MillTrigger.MkMillTrigger (Just PlayerRelation.Opponent) (Filter.Not (Filter.HasCardType CardType.Land)) Batching.EachOccurrence)
      " {\"player\":\"Opponent\",\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- The Wise Mothman's "whenever one or more nonland cards are milled".
  Spec.it s "no player writes no key, and OneOrMore writes its key" $
    CommonSpec.assertCodec
      s
      MillTrigger.codec
      (MillTrigger.MkMillTrigger Nothing (Filter.Not (Filter.HasCardType CardType.Land)) Batching.OneOrMore)
      " {\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}},\"batching\":\"OneOrMore\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s MillTrigger.codec
