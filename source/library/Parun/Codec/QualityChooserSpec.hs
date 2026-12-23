{-# LANGUAGE Safe #-}

module Parun.Codec.QualityChooserSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.QualityChooser as QualityChooser
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ChoiceDistinct as ChoiceDistinct
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.Hop as Hop
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.QualityChooser as QualityChooser
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.QualityChooser" $ do
  Spec.it s "Player" $
    CommonSpec.assertCodec s QualityChooser.codec (QualityChooser.Player (PlayerRef.HolderOfBound Holder.Controller Hop.Itself (SlotName.MkSlotName (Text.pack "target")))) " {\"type\":\"Player\",\"value\":{\"type\":\"HolderOfBound\",\"value\":{\"holder\":\"Controller\",\"hop\":\"Itself\",\"slot\":\"target\"}}} "
  Spec.it s "EachPlayer" $
    CommonSpec.assertCodec s QualityChooser.codec (QualityChooser.EachPlayer (PlayerRef.Relative PlayerRelation.AnyPlayer) ChoiceDistinct.Distinct) " {\"type\":\"EachPlayer\",\"value\":{\"distinct\":\"Distinct\"}} "
  -- Expert-Level Safe: you and target opponent each.
  Spec.it s "EachPlayer of the players a reference names" $
    CommonSpec.assertCodec s QualityChooser.codec (QualityChooser.EachPlayer (PlayerRef.Together (PlayerRef.Relative PlayerRelation.You :| [PlayerRef.InSlot (SlotName.MkSlotName (Text.pack "target"))])) ChoiceDistinct.MayRepeat) " {\"type\":\"EachPlayer\",\"value\":{\"players\":{\"type\":\"Together\",\"value\":[{\"type\":\"Relative\",\"value\":\"You\"},{\"type\":\"InSlot\",\"value\":\"target\"}]}}} "
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s QualityChooser.codec
