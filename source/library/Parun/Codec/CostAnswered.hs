{-# LANGUAGE Safe #-}

module Parun.Codec.CostAnswered where

import qualified Parun.Codec.CostAnswer as CostAnswer
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CostAnswered as CostAnswered

-- | Runtime-only: GameEvent serialises transcripts, never card data.
codec :: Codec.Codec CostAnswered.CostAnswered
codec =
  Fields.object $
    CostAnswered.MkCostAnswered
      <$> Fields.required "payer" PlayerId.codec CostAnswered.payer
      <*> Fields.required "controller" PlayerId.codec CostAnswered.controller
      <*> Fields.required "answer" CostAnswer.codec CostAnswered.answer
