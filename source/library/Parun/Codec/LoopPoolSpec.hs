{-# LANGUAGE Safe #-}

module Parun.Codec.LoopPoolSpec where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LoopPool as LoopPool
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterCause as CounterCause
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.LifeLossCause as LifeLossCause
import qualified Parun.Types.LoopPool as LoopPool
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LoopPool" $ do
  Spec.it s "Losses" $
    CommonSpec.assertCodec
      s
      LoopPool.codec
      (LoopPool.Losses LifeLossCause.ByEffect (Map.singleton (PlayerId.MkPlayerId 1) (Seq.fromList [4, 4])))
      " {\"type\":\"Losses\",\"value\":[\"ByEffect\",{\"1\":[4,4]}]} "
  Spec.it s "Gains" $
    CommonSpec.assertCodec s LoopPool.codec (LoopPool.Gains (Map.singleton (PlayerId.MkPlayerId 1) (Seq.fromList [2, 4]))) " {\"type\":\"Gains\",\"value\":{\"1\":[2,4]}} "
  -- The event's own wire form is Parun.Codec.DamageEventSpec's.
  Spec.it s "Damage" $ CommonSpec.assertCodec s LoopPool.codec (LoopPool.Damage Seq.empty) " {\"type\":\"Damage\",\"value\":[]} "
  Spec.it s "Counters" $
    CommonSpec.assertCodec
      s
      LoopPool.codec
      (LoopPool.Counters (Seq.singleton (ObjectId.MkObjectId 1, Map.singleton (CounterCause.ByEffect (PlayerId.MkPlayerId 2)) (Map.singleton CounterKind.PlusOnePlusOne 3))))
      " {\"type\":\"Counters\",\"value\":[[1,[{\"key\":{\"type\":\"ByEffect\",\"value\":2},\"value\":[{\"key\":{\"type\":\"PlusOnePlusOne\"},\"value\":3}]}]]]} "
  Spec.it s "Losers" $
    CommonSpec.assertCodec s LoopPool.codec (LoopPool.Losers (Set.singleton (PlayerId.MkPlayerId 1))) " {\"type\":\"Losers\",\"value\":[1]} "
  Spec.it s "Attachments" $ CommonSpec.assertCodec s LoopPool.codec (LoopPool.Attachments Seq.empty) " {\"type\":\"Attachments\",\"value\":[]} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LoopPool.codec
