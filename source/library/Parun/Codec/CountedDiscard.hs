{-# LANGUAGE Safe #-}

module Parun.Codec.CountedDiscard where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CountedDiscard as CountedDiscard

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Discard's Counted arm.
--
-- The bound slot and an unset `revealed` are ELIDED, Parun.Codec.Destroy's rule, so a card that
-- neither looks back at what it discarded nor reveals it writes only the two keys it always did.
codec :: Codec.Codec CountedDiscard.CountedDiscard
codec =
  Fields.object $
    CountedDiscard.MkCountedDiscard
      <$> Fields.required "player" PlayerRef.codec CountedDiscard.player
      <*> Fields.required "quantity" Quantity.codec CountedDiscard.quantity
      <*> Fields.defaulted "discarded" Nothing (Common.maybe SlotName.codec) CountedDiscard.discarded
      <*> Fields.defaulted "revealed" False Common.boolean CountedDiscard.revealed
