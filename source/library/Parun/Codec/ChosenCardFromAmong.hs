{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenCardFromAmong where

import qualified Data.Set as Set
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.DifferentIn as DifferentIn
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.HowMany as HowMany
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.OnePer as OnePer
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.TotalCap as TotalCap
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.ChosenCardFromAmong as ChosenCardFromAmong
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | A bare object keyed by the record's field names, the shape every other
-- 'Parun.Types.ObjectRef' payload record takes.
--
-- @count@ and @chooser@ are defaulted rather than required, so the printed
-- singular addressed to the resolving controller -- which is every "from among
-- them" but Ancestral Memories', Animal Magnetism's and the "up to" ones --
-- writes neither. @total@, @onePer@ and @pileChooser@ are elided rather than
-- written null, @differentIn@ rather than written empty, @faceUpPile@ rather
-- than written false, @selection@ rather than written ByChoice, and @rest@
-- rather than written false.
codec :: Codec.Codec ChosenCardFromAmong.ChosenCardFromAmong
codec =
  Fields.object $
    ChosenCardFromAmong.MkChosenCardFromAmong
      <$> Fields.required "slot" SlotName.codec ChosenCardFromAmong.slot
      <*> Fields.required "filter" (Filter.codec Keyword.codec) ChosenCardFromAmong.filter
      <*> Fields.defaulted "count" HowMany.one HowMany.codec ChosenCardFromAmong.count
      <*> Fields.defaulted "total" Nothing (Common.maybe TotalCap.codec) ChosenCardFromAmong.total
      <*> Fields.defaulted "onePer" Nothing (Common.maybe OnePer.codec) ChosenCardFromAmong.onePer
      <*> Fields.defaulted "differentIn" Set.empty (Common.set DifferentIn.codec) ChosenCardFromAmong.differentIn
      <*> Fields.defaulted "chooser" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec ChosenCardFromAmong.chooser
      <*> Fields.defaulted "pileChooser" Nothing (Common.maybe PlayerRef.codec) ChosenCardFromAmong.pileChooser
      <*> Fields.defaulted "faceUpPile" False Common.boolean ChosenCardFromAmong.faceUpPile
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec ChosenCardFromAmong.selection
      <*> Fields.defaulted "rest" False Common.boolean ChosenCardFromAmong.rest
