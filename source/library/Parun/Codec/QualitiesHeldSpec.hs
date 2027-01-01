{-# LANGUAGE Safe #-}

module Parun.Codec.QualitiesHeldSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.QualitiesHeld as QualitiesHeld
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.HeldShare as HeldShare
import qualified Parun.Types.QualitiesHeld as QualitiesHeld
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.QualitiesHeld" $ do
  let held = QualitiesHeld.MkQualitiesHeld (SlotName.MkSlotName (Text.pack "cards"))
  Spec.it s "any of them" $ CommonSpec.assertCodec s QualitiesHeld.codec (held HeldShare.Some) " {\"slot\":\"cards\"} "
  Spec.it s "the most common" $ CommonSpec.assertCodec s QualitiesHeld.codec (held HeldShare.MostCommon) " {\"share\":\"MostCommon\",\"slot\":\"cards\"} "
