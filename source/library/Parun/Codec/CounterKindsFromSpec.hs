{-# LANGUAGE Safe #-}

module Parun.Codec.CounterKindsFromSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterKindsFrom as CounterKindsFrom
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterKindsFrom as CounterKindsFrom
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterKindsFrom" $ do
  -- Exotic Pets' "among creatures you control".
  Spec.it s "KindsOn" $
    CommonSpec.assertCodec
      s
      CounterKindsFrom.codec
      (CounterKindsFrom.KindsOn (ObjectRef.EachMatching (Filter.And [])))
      " {\"type\":\"KindsOn\",\"value\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"And\",\"value\":[]}}} "
  -- Aragorn, Company Leader's "those kinds of counters".
  Spec.it s "KindsBound" $
    CommonSpec.assertCodec
      s
      CounterKindsFrom.codec
      (CounterKindsFrom.KindsBound (SlotName.MkSlotName (Text.pack "thoseKinds")))
      " {\"type\":\"KindsBound\",\"value\":\"thoseKinds\"} "
  -- Kathril, Aspect Warper's hexproof counters.
  Spec.it s "KeywordsOn" $
    CommonSpec.assertCodec
      s
      CounterKindsFrom.codec
      (CounterKindsFrom.KeywordsOn (KeywordDesignator.OfFamily KeywordFamily.Hexproof) (ObjectRef.EachMatching (Filter.And [])))
      " {\"type\":\"KeywordsOn\",\"value\":{\"keyword\":{\"type\":\"OfFamily\",\"value\":\"Hexproof\"},\"ref\":{\"type\":\"EachMatching\",\"value\":{\"type\":\"And\",\"value\":[]}}}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterKindsFrom.codec
