{-# LANGUAGE Safe #-}

module Parun.Codec.CausingEntry where

import qualified Parun.Codec.EntryBearer as EntryBearer
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CausingEntry as CausingEntry
import qualified Parun.Types.EntryBearer as EntryBearer.Type
import qualified Parun.Types.Filter as Filter.Type

codec :: Codec.Codec CausingEntry.CausingEntry
codec =
  Fields.object $
    CausingEntry.MkCausingEntry
      <$> Fields.defaulted "entrant" (Filter.Type.And []) (Filter.codec Keyword.codec) CausingEntry.entrant
      <*> Fields.defaulted "bearer" EntryBearer.Type.AnyObject EntryBearer.codec CausingEntry.bearer
