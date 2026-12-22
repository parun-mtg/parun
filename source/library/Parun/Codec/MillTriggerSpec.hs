{-# LANGUAGE Safe #-}

module Parun.Codec.MillTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.MillTrigger as MillTrigger
import qualified Parun.JsonCodec.Common as Common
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
    Common.assertCodec
      s
      MillTrigger.codec
      (MillTrigger.MkMillTrigger (Just PlayerRelation.Opponent) (Filter.Not (Filter.HasCardType CardType.Land)) Batching.EachOccurrence)
      " {\"player\":\"Opponent\",\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}}} "
  -- The Wise Mothman's "whenever one or more nonland cards are milled".
  Spec.it s "no player writes no key, and OneOrMore writes its key" $
    Common.assertCodec
      s
      MillTrigger.codec
      (MillTrigger.MkMillTrigger Nothing (Filter.Not (Filter.HasCardType CardType.Land)) Batching.OneOrMore)
      " {\"filter\":{\"type\":\"Not\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Land\"}},\"batching\":\"OneOrMore\"} "
  Spec.it s "has a schema" $ Common.assertHasSchema s MillTrigger.codec
