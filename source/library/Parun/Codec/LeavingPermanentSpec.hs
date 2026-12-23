{-# LANGUAGE Safe #-}

module Parun.Codec.LeavingPermanentSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.LeavingPermanent as LeavingPermanent
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.LeavingPermanent as LeavingPermanent
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.LeavingPermanent" $ do
  Spec.it s "Self" $
    CommonSpec.assertCodec s LeavingPermanent.codec LeavingPermanent.Self " {\"type\":\"Self\"} "
  Spec.it s "Matching" $
    CommonSpec.assertCodec
      s
      LeavingPermanent.codec
      (LeavingPermanent.Matching (Filter.Not Filter.IsSource))
      " {\"type\":\"Matching\",\"value\":{\"type\":\"Not\",\"value\":{\"type\":\"IsSource\"}}} "
  Spec.it s "Attached" $
    CommonSpec.assertCodec s LeavingPermanent.codec LeavingPermanent.Attached " {\"type\":\"Attached\"} "
  Spec.it s "Haunted" $
    CommonSpec.assertCodec s LeavingPermanent.codec LeavingPermanent.Haunted " {\"type\":\"Haunted\"} "
  Spec.it s "Bound" $
    CommonSpec.assertCodec
      s
      LeavingPermanent.codec
      (LeavingPermanent.Bound (SlotName.MkSlotName (Text.pack "target")))
      " {\"type\":\"Bound\",\"value\":\"target\"} "
  Spec.it s "Chosen" $
    CommonSpec.assertCodec s LeavingPermanent.codec LeavingPermanent.Chosen " {\"type\":\"Chosen\"} "
  Spec.it s "has a schema" $ CommonSpec.assertHasSchema s LeavingPermanent.codec
