{-# LANGUAGE Safe #-}

module Parun.Codec.ExchangeSidesSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ExchangeSides as ExchangeSides
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ExchangeSides as ExchangeSides
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ExchangeSides" $ do
  Spec.it s "WithController" $
    CommonSpec.assertCodec
      s
      ExchangeSides.codec
      (ExchangeSides.WithController (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"WithController\",\"value\":\"target\"} "
  Spec.it s "BetweenTargets" $
    CommonSpec.assertCodec
      s
      ExchangeSides.codec
      (ExchangeSides.BetweenTargets (SlotName.MkSlotName (Text.pack "players")))
      " {\"type\":\"BetweenTargets\",\"value\":\"players\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ExchangeSides.codec
