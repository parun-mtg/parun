{-# LANGUAGE Safe #-}

module Parun.Codec.HoldsBoundSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.HoldsBound as HoldsBound
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.BoundReading as BoundReading
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HoldsBound as HoldsBound
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.HoldsBound" $ do
  -- A natural stands in for the filter; Parun.Codec.FilterSpec's
  -- "HoldsBoundAtLeast" has the real one.
  Spec.it s "MkHoldsBound" $
    CommonSpec.assertCodec
      s
      (HoldsBound.codec Common.natural)
      ( HoldsBound.MkHoldsBound
          { HoldsBound.holder = Holder.Controller,
            HoldsBound.reading = BoundReading.BeforeMove,
            HoldsBound.atLeast = 2,
            HoldsBound.slot = SlotName.MkSlotName (Text.pack "discarded"),
            HoldsBound.filter = 3
          }
      )
      " {\"holder\":\"Controller\",\"reading\":\"BeforeMove\",\"atLeast\":2,\"slot\":\"discarded\",\"filter\":3} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s (HoldsBound.codec Common.natural)
