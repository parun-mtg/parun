{-# LANGUAGE Safe #-}

module Parun.Codec.CoinFlipTriggerSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CoinFlipTrigger as CoinFlipTrigger
import qualified Parun.Types.FlipOutcome as FlipOutcome
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.CoinFlipTrigger" $ do
  -- Karplusan Minotaur's "whenever you lose a coin flip".
  Spec.it s "round-trips both keys" $
    CommonSpec.assertCodec
      s
      CoinFlipTrigger.codec
      (CoinFlipTrigger.MkCoinFlipTrigger PlayerRelation.You FlipOutcome.Lost)
      " {\"player\":\"You\",\"outcome\":\"Lost\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s CoinFlipTrigger.codec
