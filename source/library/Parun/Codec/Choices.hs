{-# LANGUAGE Safe #-}

module Parun.Codec.Choices where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Parun.Codec.CostOffer as CostOffer
import qualified Parun.Codec.Mana as Mana
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.ModeIndex as ModeIndex
import qualified Parun.Codec.Reference as Reference
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Choices as Choices
import qualified Parun.Types.SlotName as SlotName

codec :: Codec.Codec Choices.Choices
codec = Fields.object fields

-- | The keys alone, which Parun.Codec.Casting and Parun.Codec.Activation write
-- into their own objects.
fields :: Fields.Fields Choices.Choices Choices.Choices
fields =
  Choices.MkChoices
    <$> Fields.defaulted "targets" Nothing (Common.maybe (Common.list Reference.codec)) Choices.targets
    <*> Fields.defaulted "targetsBySlot" Map.empty (Common.textMap SlotName.unwrap (Right . SlotName.MkSlotName) (Common.seq Reference.codec)) Choices.targetsBySlot
    <*> Fields.defaulted "modes" Nothing (Common.maybe (Common.seq ModeIndex.codec)) Choices.modes
    <*> Fields.defaulted "x" Nothing (Common.maybe Common.natural) Choices.x
    <*> Fields.defaulted "cost" Nothing (Common.maybe ManaCost.codec) Choices.cost
    <*> Fields.defaulted "costOffer" Nothing (Common.maybe CostOffer.codec) Choices.costOffer
    <*> Fields.defaulted "costOrder" Nothing (Common.maybe (Common.list Common.natural)) Choices.costOrder
    <*> Fields.defaulted "mana" Seq.empty (Common.seq (Common.maybe Reference.codec)) Choices.manaSources
    <*> Fields.defaulted "yields" Seq.empty (Common.seq Mana.codec) Choices.manaYields
