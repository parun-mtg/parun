{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseGroup where

import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.Grouping as Grouping
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.ChooseGroup as ChooseGroup
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec ChooseGroup.ChooseGroup
codec =
  Fields.object $
    ChooseGroup.MkChooseGroup
      <$> Fields.required "among" Grouping.codec ChooseGroup.among
      <*> Fields.required "slot" SlotName.codec ChooseGroup.slot
      <*> Fields.defaulted "about" Nothing (Common.maybe ObjectRef.codec) ChooseGroup.about
      <*> Fields.defaulted "chooser" (PlayerRef.Type.Relative PlayerRelation.You) PlayerRef.codec ChooseGroup.chooser
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec ChooseGroup.selection
