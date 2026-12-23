{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseGroupSpec where

import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ChooseGroup as ChooseGroup
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.Grouping as Grouping
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s =
  let you = PlayerRef.Relative PlayerRelation.You
   in Spec.describe s "Parun.Codec.ChooseGroup" $ do
        Spec.it s "MkChooseGroup, a sector (Space Beleren)" $
          CommonSpec.assertCodec
            s
            ChooseGroup.codec
            (ChooseGroup.MkChooseGroup Grouping.Sectors (SlotName.MkSlotName (Text.pack "sector")) Nothing you CardSelection.ByChoice)
            " {\"among\":{\"type\":\"Sectors\"},\"slot\":\"sector\"} "
        Spec.it s "MkChooseGroup, a labelled pile (Raging River)" $
          CommonSpec.assertCodec
            s
            ChooseGroup.codec
            (ChooseGroup.MkChooseGroup (Grouping.Piles (SlotName.MkSlotName (Text.pack "left") :| [SlotName.MkSlotName (Text.pack "right")])) (SlotName.MkSlotName (Text.pack "chosenPile")) (Just (ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "attacker")))) you CardSelection.ByChoice)
            " {\"among\":{\"type\":\"Piles\",\"value\":[\"left\",\"right\"]},\"slot\":\"chosenPile\",\"about\":{\"type\":\"InSlot\",\"value\":\"attacker\"}} "
        Spec.it s "MkChooseGroup, an opponent's pick (Hostile Negotiations)" $
          CommonSpec.assertCodec
            s
            ChooseGroup.codec
            (ChooseGroup.MkChooseGroup (Grouping.Piles (SlotName.MkSlotName (Text.pack "first") :| [SlotName.MkSlotName (Text.pack "second")])) (SlotName.MkSlotName (Text.pack "chosen")) Nothing (PlayerRef.Relative PlayerRelation.Opponent) CardSelection.ByChoice)
            " {\"among\":{\"type\":\"Piles\",\"value\":[\"first\",\"second\"]},\"slot\":\"chosen\",\"chooser\":{\"type\":\"Relative\",\"value\":\"Opponent\"}} "
        Spec.it s "MkChooseGroup, a pile at random (Whims of the Fates)" $
          CommonSpec.assertCodec
            s
            ChooseGroup.codec
            (ChooseGroup.MkChooseGroup (Grouping.Piles (SlotName.MkSlotName (Text.pack "first") :| [SlotName.MkSlotName (Text.pack "second"), SlotName.MkSlotName (Text.pack "third")])) (SlotName.MkSlotName (Text.pack "doomed")) Nothing you CardSelection.AtRandom)
            " {\"among\":{\"type\":\"Piles\",\"value\":[\"first\",\"second\",\"third\"]},\"slot\":\"doomed\",\"selection\":\"AtRandom\"} "
        Spec.it s "has a schema" $ CommonSpec.assertHasSchema s ChooseGroup.codec
