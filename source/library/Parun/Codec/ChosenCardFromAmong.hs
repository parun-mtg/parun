{-# LANGUAGE ApplicativeDo #-}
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
codec = Fields.object $ do
  slot <- Fields.required "slot" SlotName.codec ChosenCardFromAmong.slot
  filter_ <- Fields.required "filter" (Filter.codec Keyword.codec) ChosenCardFromAmong.filter
  count <- Fields.defaulted "count" HowMany.one HowMany.codec ChosenCardFromAmong.count
  total <- Fields.defaulted "total" Nothing (Common.maybe TotalCap.codec) ChosenCardFromAmong.total
  onePer <- Fields.defaulted "onePer" Nothing (Common.maybe OnePer.codec) ChosenCardFromAmong.onePer
  differentIn <- Fields.defaulted "differentIn" Set.empty (Common.set DifferentIn.codec) ChosenCardFromAmong.differentIn
  chooser <- Fields.defaulted "chooser" (PlayerRef.Relative PlayerRelation.You) PlayerRef.codec ChosenCardFromAmong.chooser
  pileChooser <- Fields.defaulted "pileChooser" Nothing (Common.maybe PlayerRef.codec) ChosenCardFromAmong.pileChooser
  faceUpPile <- Fields.defaulted "faceUpPile" False Common.boolean ChosenCardFromAmong.faceUpPile
  selection <- Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec ChosenCardFromAmong.selection
  rest <- Fields.defaulted "rest" False Common.boolean ChosenCardFromAmong.rest
  pure
    ChosenCardFromAmong.MkChosenCardFromAmong
      { ChosenCardFromAmong.slot = slot,
        ChosenCardFromAmong.filter = filter_,
        ChosenCardFromAmong.count = count,
        ChosenCardFromAmong.total = total,
        ChosenCardFromAmong.onePer = onePer,
        ChosenCardFromAmong.differentIn = differentIn,
        ChosenCardFromAmong.chooser = chooser,
        ChosenCardFromAmong.pileChooser = pileChooser,
        ChosenCardFromAmong.faceUpPile = faceUpPile,
        ChosenCardFromAmong.selection = selection,
        ChosenCardFromAmong.rest = rest
      }
