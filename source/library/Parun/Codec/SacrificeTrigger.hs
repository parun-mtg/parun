{-# LANGUAGE Safe #-}

module Parun.Codec.SacrificeTrigger where

import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.Batching as Batching
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.KeywordDesignator as KeywordDesignator
import qualified Parun.Codec.PlayerRelation as PlayerRelation
import qualified Parun.Codec.SacrificeCause as SacrificeCause
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Batching as BatchingType
import qualified Parun.Types.PlayerActsOn as PlayerActsOn
import qualified Parun.Types.PlayerRelation as PlayerRelationType
import qualified Parun.Types.SacrificeTrigger as SacrificeTrigger

-- | A bare object: Parun.Codec.PlayerActsOn's two keys, flattened, beside
-- "batching", which EachOccurrence leaves out, and "cause" and
-- "whileCasting", which Nothing leaves out.
--
-- Unprinted: `whileCasting` on another player's sacrifice, which would ask
-- whether that player, not the trigger's controller, is casting. It is
-- refused, and Parun.Codec.SacrificeTriggerSpec's "rejects whileCasting on
-- another player's sacrifice" proves the refusal.
codec :: Codec.Codec SacrificeTrigger.SacrificeTrigger
codec =
  Fields.objectWith castByYou $
    ( \player filter_ batching cause whileCasting ->
        SacrificeTrigger.MkSacrificeTrigger
          { SacrificeTrigger.acts = PlayerActsOn.MkPlayerActsOn {PlayerActsOn.player = player, PlayerActsOn.filter = filter_},
            SacrificeTrigger.batching = batching,
            SacrificeTrigger.cause = cause,
            SacrificeTrigger.whileCasting = whileCasting
          }
    )
      <$> Fields.required "player" PlayerRelation.codec (PlayerActsOn.player . SacrificeTrigger.acts)
      <*> Fields.required "filter" (Filter.codec Keyword.codec) (PlayerActsOn.filter . SacrificeTrigger.acts)
      <*> Fields.defaulted "batching" BatchingType.EachOccurrence Batching.codec SacrificeTrigger.batching
      <*> Fields.optional "cause" SacrificeCause.codec SacrificeTrigger.cause
      <*> Fields.optional "whileCasting" (KeywordDesignator.codec Keyword.codec) SacrificeTrigger.whileCasting

castByYou :: SacrificeTrigger.SacrificeTrigger -> Either Text.Text SacrificeTrigger.SacrificeTrigger
castByYou t
  | Maybe.isJust (SacrificeTrigger.whileCasting t) && PlayerActsOn.player (SacrificeTrigger.acts t) /= PlayerRelationType.You = Left (Text.pack "SacrificeTrigger: whileCasting on another player's sacrifice is unprinted and not supported")
  | otherwise = Right t
