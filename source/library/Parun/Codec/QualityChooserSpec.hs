{-# LANGUAGE Safe #-}

module Parun.Codec.QualityChooserSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.QualityChooser as QualityChooser
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.QualityChooser" $ do
  Spec.it s "Player" $
    Common.assertCodec s QualityChooser.codec (QualityChooser.Player (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "target")))) " {\"type\":\"Player\",\"value\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"target\"}}} "
  Spec.it s "EachPlayer" $
    Common.assertCodec s QualityChooser.codec (QualityChooser.EachPlayer ChoiceDistinct.Distinct) " {\"type\":\"EachPlayer\",\"value\":\"Distinct\"} "
  Spec.it s "has a schema" $
    Common.assertHasSchema s QualityChooser.codec
