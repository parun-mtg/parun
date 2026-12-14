{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.ChooseDamageSource where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChooseDamageSource as ChooseDamageSource

-- | A bare object keyed by the record's field names, both required.
codec :: Codec.Codec ChooseDamageSource.ChooseDamageSource
codec = Fields.object $ do
  filter_ <- Fields.required "filter" (Filter.codec Keyword.codec) ChooseDamageSource.filter
  slot <- Fields.required "slot" SlotName.codec ChooseDamageSource.slot
  pure
    ChooseDamageSource.MkChooseDamageSource
      { ChooseDamageSource.filter = filter_,
        ChooseDamageSource.slot = slot
      }
