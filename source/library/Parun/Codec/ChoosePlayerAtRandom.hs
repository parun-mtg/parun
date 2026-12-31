{-# LANGUAGE Safe #-}

module Parun.Codec.ChoosePlayerAtRandom where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChoosePlayerAtRandom as ChoosePlayerAtRandom

-- | A bare object keyed by the record's field names. The scope is REQUIRED
-- rather than defaulted, for Parun.Codec.ChoosePlayer's reason: "choose an
-- opponent at random" and "choose a player at random" are different printed
-- sentences, and picking one as the default would let the other be written by
-- omission.
codec :: Codec.Codec ChoosePlayerAtRandom.ChoosePlayerAtRandom
codec =
  Fields.object $
    ChoosePlayerAtRandom.MkChoosePlayerAtRandom
      <$> Fields.required "scope" PlayerScope.codec ChoosePlayerAtRandom.scope
      <*> Fields.required "slot" SlotName.codec ChoosePlayerAtRandom.slot
      <*> Fields.defaulted "excluding" Nothing (Common.maybe PlayerRef.codec) ChoosePlayerAtRandom.excluding
      <*> Fields.defaulted "whose" Nothing (Common.maybe Condition.codec) ChoosePlayerAtRandom.whose
