{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.AbilityPutOntoStack where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.AbilityPutOntoStack as AbilityPutOntoStack

-- | Parun.Codec.Exploited's shape: a bare object keyed by the record's field
-- names. Runtime-only, GameEvent serialising transcripts rather than card data.
codec :: Codec.Codec AbilityPutOntoStack.AbilityPutOntoStack
codec = Fields.object $ do
  controller <- Fields.required "controller" PlayerId.codec AbilityPutOntoStack.controller
  ability <- Fields.required "ability" ObjectId.codec AbilityPutOntoStack.ability
  pure
    AbilityPutOntoStack.MkAbilityPutOntoStack
      { AbilityPutOntoStack.controller = controller,
        AbilityPutOntoStack.ability = ability
      }
