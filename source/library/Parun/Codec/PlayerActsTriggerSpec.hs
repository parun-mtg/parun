{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerActsTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggerFrequency as TriggerFrequency

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.PlayerActsTrigger" $ do
  -- Matoya, Archon Elder: every time writes no frequency key.
  Spec.it s "writes no frequency for EveryTime" $
    CommonSpec.assertCodec
      s
      PlayerActsTrigger.codec
      (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.Scry PlayerRelation.You ()) TriggerFrequency.EveryTime False)
      " {\"action\":\"Scry\",\"player\":\"You\"} "
  -- Whispering Snitch: the first time each turn.
  Spec.it s "round-trips FirstTimeEachTurn" $
    CommonSpec.assertCodec
      s
      PlayerActsTrigger.codec
      (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.Surveil PlayerRelation.You ()) TriggerFrequency.FirstTimeEachTurn False)
      " {\"action\":\"Surveil\",\"player\":\"You\",\"frequency\":\"FirstTimeEachTurn\"} "
  -- Third Little Pig: "one or more other cards".
  Spec.it s "round-trips others" $
    CommonSpec.assertCodec
      s
      PlayerActsTrigger.codec
      (PlayerActsTrigger.MkPlayerActsTrigger (PlayerActed.MkPlayerActed PlayerAction.Conjure PlayerRelation.You ()) TriggerFrequency.EveryTime True)
      " {\"action\":\"Conjure\",\"player\":\"You\",\"others\":true} "
