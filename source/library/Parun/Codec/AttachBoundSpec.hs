{-# LANGUAGE Safe #-}

module Parun.Codec.AttachBoundSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.AttachBound as AttachBound
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.AttachBound as AttachBound
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.AttachBound" $ do
  -- CR 701.3a: the bound object moves to the targeted destination, so the two
  -- slot names are not interchangeable and both keys are required.
  Spec.it s "MkAttachBound, both keys" $
    CommonSpec.assertCodec
      s
      AttachBound.codec
      ( AttachBound.MkAttachBound
          { AttachBound.subject = SlotName.MkSlotName (Text.pack "became"),
            AttachBound.destination = SlotName.MkSlotName (Text.pack "target")
          }
      )
      " {\"subject\":\"became\",\"destination\":\"target\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s AttachBound.codec
