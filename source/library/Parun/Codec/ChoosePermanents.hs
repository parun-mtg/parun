{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePermanents where

import qualified Parun.Codec.CausedAct as CausedAct
import qualified Parun.Codec.ChosenPermanents as ChosenPermanents
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoosePermanents as ChoosePermanents

-- | A bare object keyed by the record's field names, Parun.Codec.AnyNumberDiscard's
-- shape.
codec :: Codec.Codec ChoosePermanents.ChoosePermanents
codec =
  Fields.object $
    ChoosePermanents.MkChoosePermanents
      <$> Fields.required "permanents" ChosenPermanents.codec ChoosePermanents.permanents
      <*> Fields.required "slot" SlotName.codec ChoosePermanents.slot
      <*> Fields.defaulted "pileChooser" Nothing (Common.maybe PlayerRef.codec) ChoosePermanents.pileChooser
      <*> Fields.defaulted "rest" Nothing (Common.maybe SlotName.codec) ChoosePermanents.rest
      <*> Fields.defaulted "linked" False Common.boolean ChoosePermanents.linked
      <*> Fields.defaulted "act" Nothing (Common.maybe CausedAct.codec) ChoosePermanents.act
      <*> Fields.defaulted "secret" False Common.boolean ChoosePermanents.secret
