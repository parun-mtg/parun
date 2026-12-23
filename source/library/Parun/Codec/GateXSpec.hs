{-# LANGUAGE Safe #-}

module Parun.Codec.GateXSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.GateX as GateX
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.GateX as GateX
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.GateX" $ do
  Spec.it s "Defined" $
    CommonSpec.assertCodec
      s
      GateX.codec
      (GateX.Defined (Quantity.Literal 2))
      " {\"type\":\"Defined\",\"value\":{\"type\":\"Literal\",\"value\":2}} "
  -- Flameblast Dragon's: no cap, so no upTo key.
  Spec.it s "Chosen, uncapped" $
    CommonSpec.assertCodec
      s
      GateX.codec
      (GateX.Chosen (SlotName.MkSlotName (Text.pack "x")) Nothing)
      " {\"type\":\"Chosen\",\"value\":{\"slot\":\"x\"}} "
  Spec.it s "Chosen, capped" $
    CommonSpec.assertCodec
      s
      GateX.codec
      (GateX.Chosen (SlotName.MkSlotName (Text.pack "x")) (Just (Quantity.Literal 3)))
      " {\"type\":\"Chosen\",\"value\":{\"slot\":\"x\",\"upTo\":{\"type\":\"Literal\",\"value\":3}}} "
