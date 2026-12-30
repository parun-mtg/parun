{-# LANGUAGE Safe #-}

module Parun.Codec.VoteObjects where

import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.VoteObjects as VoteObjects

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.VoteChoices' Objects arm.
codec :: Codec.Codec VoteObjects.VoteObjects
codec =
  Fields.object $
    VoteObjects.MkVoteObjects
      <$> Fields.required "filter" (Filter.codec Keyword.codec) VoteObjects.filter
      <*> Fields.required "slot" SlotName.codec VoteObjects.slot
      <*> Fields.defaulted "anyVotes" False Common.boolean VoteObjects.anyVotes
      <*> Fields.optional "others" SlotName.codec VoteObjects.others
      <*> Fields.optional "graveyards" PlayerScope.codec VoteObjects.graveyards
