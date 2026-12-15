{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.HostOfBound where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.HostOfBound as HostOfBound

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.ObjectRef's HostOfBound arm.
codec :: Codec.Codec HostOfBound.HostOfBound
codec = Fields.object $ do
  slot <- Fields.required "slot" SlotName.codec HostOfBound.slot
  filter_ <- Fields.optional "filter" (Filter.codec Keyword.codec) HostOfBound.filter
  pure
    HostOfBound.MkHostOfBound
      { HostOfBound.slot = slot,
        HostOfBound.filter = filter_
      }
