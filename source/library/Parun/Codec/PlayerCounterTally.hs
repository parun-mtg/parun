{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerCounterTally where

import qualified Parun.Codec.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerCounterTally as PlayerCounterTally

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464). The tag that picks it is
-- Parun.Codec.Quantity's "PlayerCounters", which this module is deliberately not
-- named after -- see Parun.Types.PlayerCounterTally. An absent "kind" is every
-- kind.
codec :: Codec.Codec PlayerCounterTally.PlayerCounterTally
codec =
  Fields.object $
    PlayerCounterTally.MkPlayerCounterTally
      <$> Fields.required "player" PlayerRef.codec PlayerCounterTally.player
      <*> Fields.defaulted "kind" Nothing (Common.maybe PlayerCounterKind.codec) PlayerCounterTally.kind
