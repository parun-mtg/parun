{-# LANGUAGE Safe #-}

module Parun.Codec.EntryRestriction where

import qualified Parun.Codec.Affected as Affected
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntryRestriction as EntryRestriction

-- | An object with two named keys, both REQUIRED. "origins" has no defensible
-- default: the empty set would silently disarm the prohibition, and the full
-- set would widen a card that names two zones to all seven.
codec :: Codec.Codec EntryRestriction.EntryRestriction
codec =
  Fields.object $
    EntryRestriction.MkEntryRestriction
      <$> Fields.required "affected" Affected.codec EntryRestriction.affected
      <*> Fields.required "origins" (Common.set Zone.codec) EntryRestriction.origins
