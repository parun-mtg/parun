{-# LANGUAGE Safe #-}

module Parun.Codec.CounterHolderSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CounterHolder as CounterHolder
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CounterHolder as CounterHolder
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CounterHolder" $ do
  Spec.it s "Self" $
    CommonSpec.assertCodec
      s
      CounterHolder.codec
      CounterHolder.Self
      " {\"type\":\"Self\"} "
  -- Wickersmith's Tools' "on a creature".
  Spec.it s "Permanent" $
    CommonSpec.assertCodec
      s
      CounterHolder.codec
      (CounterHolder.Permanent (Filter.HasCardType CardType.Creature) Nothing)
      " {\"type\":\"Permanent\",\"value\":{\"type\":\"HasCardType\",\"value\":\"Creature\"}} "
  -- All Will Be One's "a permanent or player".
  Spec.it s "PermanentOrPlayer" $
    CommonSpec.assertCodec
      s
      CounterHolder.codec
      (CounterHolder.Permanent (Filter.And []) (Just PlayerRelation.AnyPlayer))
      " {\"type\":\"PermanentOrPlayer\",\"value\":{\"permanent\":{\"type\":\"And\",\"value\":[]},\"player\":\"AnyPlayer\"}} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CounterHolder.codec
