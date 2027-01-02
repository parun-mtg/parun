{-# LANGUAGE Safe #-}

module Parun.Codec.CounterMotionSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterMotion as CounterMotion
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CounterMotion as CounterMotion
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterMotion" $ do
  -- Exemplar of Light's "whenever you put".
  Spec.it s "Put" $
    CommonSpec.assertCodec
      s
      CounterMotion.codec
      (CounterMotion.Put PlayerRelation.You)
      " {\"type\":\"Put\",\"value\":\"You\"} "
  -- Divine Intervention's "when you remove".
  Spec.it s "Removed by a player" $
    CommonSpec.assertCodec
      s
      CounterMotion.codec
      (CounterMotion.Removed (Just PlayerRelation.You))
      " {\"type\":\"Removed\",\"value\":\"You\"} "
  Spec.it s "Removed" $
    CommonSpec.assertCodec
      s
      CounterMotion.codec
      (CounterMotion.Removed Nothing)
      " {\"type\":\"Removed\"} "
  -- A Control Point's "when an opponent defeats it".
  Spec.it s "TakenOff" $
    CommonSpec.assertCodec
      s
      CounterMotion.codec
      (CounterMotion.TakenOff PlayerRelation.Opponent)
      " {\"type\":\"TakenOff\",\"value\":\"Opponent\"} "
