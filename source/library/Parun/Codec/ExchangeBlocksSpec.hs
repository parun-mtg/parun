{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangeBlocksSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExchangeBlocks as ExchangeBlocks
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExchangeBlocks as ExchangeBlocks
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExchangeBlocks" $ do
  -- Distinct names, so a codec swapping the two sides disagrees.
  Spec.it s "MkExchangeBlocks" $
    CommonSpec.assertCodec
      s
      ExchangeBlocks.codec
      (ExchangeBlocks.MkExchangeBlocks (SlotName.MkSlotName (Text.pack "first")) (SlotName.MkSlotName (Text.pack "second")))
      " {\"first\":\"first\",\"second\":\"second\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ExchangeBlocks.codec
