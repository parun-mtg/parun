{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerActsTrigger where

import qualified Parun.Codec.ActedCards as ActedCards
import qualified Parun.Codec.PlayerAction as PlayerAction
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.TriggerFrequency as TriggerFrequency
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActedCards as ActedCards.Type
import qualified Parun.Types.PlayerActed as PlayerActed
import qualified Parun.Types.PlayerActsTrigger as PlayerActsTrigger
import qualified Parun.Types.TriggerFrequency as TriggerFrequency.Type

-- | A bare object holding the action and the player beside the frequency;
-- EveryTime writes no key, nor does Any for the cards.
codec :: Codec.Codec PlayerActsTrigger.PlayerActsTrigger
codec =
  Fields.object $
    ( \action actor frequency cards ->
        PlayerActsTrigger.MkPlayerActsTrigger
          { PlayerActsTrigger.acted = PlayerActed.MkPlayerActed {PlayerActed.action = action, PlayerActed.player = actor, PlayerActed.causedBy = ()},
            PlayerActsTrigger.frequency = frequency,
            PlayerActsTrigger.cards = cards
          }
    )
      <$> Fields.required "action" PlayerAction.codec (PlayerActed.action . PlayerActsTrigger.acted)
      <*> Fields.required "player" PlayerRelation.codec (PlayerActed.player . PlayerActsTrigger.acted)
      <*> Fields.defaulted "frequency" TriggerFrequency.Type.EveryTime TriggerFrequency.codec PlayerActsTrigger.frequency
      <*> Fields.defaulted "cards" ActedCards.Type.Any ActedCards.codec PlayerActsTrigger.cards
