{-# LANGUAGE Safe #-}

module Parun.Codec.Cloak where

import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.TapState as TapState
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Cloak as Cloak
import qualified Parun.Types.TapState as TapState.Type

-- | The cards are optional: omitted, each instructed player cloaks the top card
-- of their own library. The order is elided when unshuffled, the tap state when
-- untapped (CR 110.5b) and the slot when absent, ManifestDread's.
codec :: Codec.Codec Cloak.Cloak
codec =
  Fields.object $
    Cloak.MkCloak
      <$> Fields.required "player" PlayerRef.codec Cloak.player
      <*> Fields.defaulted "cards" Nothing (Common.maybe ObjectRef.codec) Cloak.cards
      <*> Fields.defaulted "shuffled" False Common.boolean Cloak.shuffled
      <*> Fields.defaulted "tapped" TapState.Type.Untapped TapState.codec Cloak.tapped
      <*> Fields.defaulted "slot" Nothing (Common.maybe SlotName.codec) Cloak.slot
