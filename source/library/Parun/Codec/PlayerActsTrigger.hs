{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerActsTrigger where

import qualified Parun.Codec.PlayerAction as PlayerAction
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.TriggerFrequency as TriggerFrequency.Type

-- | A bare object holding the action and the player beside the frequency;
-- EveryTime writes no key, nor does False for the others.
codec :: Codec.Codec PlayerActsTrigger.PlayerActsTrigger
codec =
  Fields.object $
    ( \action actor frequency others ->
        PlayerActsTrigger.MkPlayerActsTrigger
          { PlayerActsTrigger.acted = PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = actor, PlayerActed.causedBy = ()},
            PlayerActsTrigger.frequency = frequency,
            PlayerActsTrigger.others = others
          }
    )
      <$> Fields.required "action" PlayerAction.codec (PlayerActed.action . PlayerActsTrigger.acted)
      <*> Fields.required "player" PlayerRelation.codec (PlayerActed.player . PlayerActsTrigger.acted)
      <*> Fields.defaulted "frequency" TriggerFrequency.Type.EveryTime TriggerFrequency.codec PlayerActsTrigger.frequency
      <*> Fields.defaulted "others" False Common.boolean PlayerActsTrigger.others
