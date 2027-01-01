{-# LANGUAGE Safe #-}

module Parun.Codec.SearchBudget where

import qualified Parun.Codec.Playout as Playout
import qualified Parun.Codec.SearchMethod as SearchMethod
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.SearchBudget as SearchBudget

codec :: Codec.Codec SearchBudget.SearchBudget
codec =
  Fields.object $
    SearchBudget.MkSearchBudget
      <$> Fields.required "samples" Common.natural SearchBudget.samples
      <*> Fields.required "turns" Common.natural SearchBudget.turns
      <*> Fields.required "prompts" Common.natural SearchBudget.prompts
      <*> Fields.required "candidates" Common.natural SearchBudget.candidates
      <*> Fields.required "playout" Playout.codec SearchBudget.playout
      <*> Fields.required "mistakes" Common.natural SearchBudget.mistakes
      <*> Fields.required "margin" Common.natural SearchBudget.margin
      <*> Fields.required "finals" Common.natural SearchBudget.finals
      <*> Fields.required "method" SearchMethod.codec SearchBudget.method
