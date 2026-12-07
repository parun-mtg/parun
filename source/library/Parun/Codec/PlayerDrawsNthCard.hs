{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.PlayerDrawsNthCard where

import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.StepBegins as StepBegins
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PlayerDrawsNthCard as PlayerDrawsNthCard

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. The ordinal and the step are ELIDED when
-- absent, so "a card" writes no key.
codec :: Codec.Codec PlayerDrawsNthCard.PlayerDrawsNthCard
codec = Fields.object $ do
  player <- Fields.required "player" PlayerRelation.codec PlayerDrawsNthCard.player
  nth <- Fields.defaulted "nth" Nothing (Common.maybe Common.natural) PlayerDrawsNthCard.nth
  within <- Fields.defaulted "within" Nothing (Common.maybe StepBegins.codec) PlayerDrawsNthCard.within
  exceptFirstInDrawStep <- Fields.defaulted "exceptFirstInDrawStep" False Common.boolean PlayerDrawsNthCard.exceptFirstInDrawStep
  pure
    PlayerDrawsNthCard.MkPlayerDrawsNthCard
      { PlayerDrawsNthCard.player = player,
        PlayerDrawsNthCard.nth = nth,
        PlayerDrawsNthCard.within = within,
        PlayerDrawsNthCard.exceptFirstInDrawStep = exceptFirstInDrawStep
      }
