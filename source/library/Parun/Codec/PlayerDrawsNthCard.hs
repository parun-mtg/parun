{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerDrawsNthCard where

import qualified Parun.Codec.Condition as Condition
import qualified Parun.Codec.PlayerScope as PlayerScope
import qualified Parun.Codec.StepBegins as StepBegins
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. The ordinal, the step and playerWho are
-- ELIDED when absent, so "a card" writes no key.
codec :: Codec.Codec PlayerDrawsNthCard.PlayerDrawsNthCard
codec =
  Fields.object $
    PlayerDrawsNthCard.MkPlayerDrawsNthCard
      <$> Fields.required "player" PlayerScope.codec PlayerDrawsNthCard.player
      <*> Fields.defaulted "nth" Nothing (Common.maybe Common.natural) PlayerDrawsNthCard.nth
      <*> Fields.defaulted "within" Nothing (Common.maybe StepBegins.codec) PlayerDrawsNthCard.within
      <*> Fields.defaulted "exceptFirstInDrawStep" False Common.boolean PlayerDrawsNthCard.exceptFirstInDrawStep
      <*> Fields.defaulted "playerWho" Nothing (Common.maybe Condition.codec) PlayerDrawsNthCard.playerWho
