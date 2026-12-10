{-# LANGUAGE Safe #-}

module Parun.Codec.ManaCostSourceSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ManaCostSource as ManaCostSource
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.ManaCostSource as ManaCostSource
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.ManaCostSource" $ do
  Spec.it s "OfObject" $
    Common.assertCodec
      s
      ManaCostSource.codec
      (ManaCostSource.OfObject Hop.Host)
      " {\"type\":\"OfObject\",\"value\":\"Host\"} "
  Spec.it s "OfMovedCard" $
    Common.assertCodec
      s
      ManaCostSource.codec
      ManaCostSource.OfMovedCard
      " {\"type\":\"OfMovedCard\"} "
  Spec.it s "Amount, Chorus of the Conclave's" $
    Common.assertCodec
      s
      ManaCostSource.codec
      (ManaCostSource.Amount (CostAmount.Announced (SlotName.MkSlotName (Text.pack "manaPaid"))))
      " {\"type\":\"Amount\",\"value\":{\"type\":\"Announced\",\"value\":\"manaPaid\"}} "
  Spec.it s "has a schema" $ Common.assertHasSchema s ManaCostSource.codec
