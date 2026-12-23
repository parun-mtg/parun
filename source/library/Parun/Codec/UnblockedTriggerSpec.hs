{-# LANGUAGE Safe #-}

module Parun.Codec.UnblockedTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.UnblockedTrigger as UnblockedTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.UnblockedTrigger as UnblockedTrigger

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.UnblockedTrigger" $ do
  Spec.it s "a bare trigger writes no keys" $
    CommonSpec.assertCodec
      s
      UnblockedTrigger.codec
      UnblockedTrigger.defaultValue
      " {} "
  Spec.it s "MkUnblockedTrigger with every key" $
    CommonSpec.assertCodec
      s
      UnblockedTrigger.codec
      (UnblockedTrigger.MkUnblockedTrigger (Filter.HasCardType CardType.Creature) Batching.OneOrMore)
      " {\"creature\":{\"type\":\"HasCardType\",\"value\":\"Creature\"},\"batching\":\"OneOrMore\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s UnblockedTrigger.codec
