{-# LANGUAGE ApplicativeDo #-}
{-# LANGUAGE Safe #-}

module Parun.Codec.EnteringTogether where

import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.CandidateId as CandidateId.Codec
import qualified Parun.Codec.ObjectId as ObjectId.Codec
import qualified Parun.Codec.OptionalDecision as OptionalDecision.Codec
import qualified Parun.Codec.PlayerId as PlayerId.Codec
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.EnteringTogether as EnteringTogether
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.OptionalDecision as OptionalDecision

-- | Every field defaulted to empty, so a batch nothing has entered yet is `{}`.
codec :: Codec.Codec EnteringTogether.EnteringTogether
codec = Fields.object $ do
  arrivals <- Fields.defaulted "arrivals" Seq.empty (Common.seq ObjectId.Codec.codec) EnteringTogether.arrivals
  minted <- Fields.defaulted "minted" Seq.empty (Common.seq ObjectId.Codec.codec) EnteringTogether.minted
  substitutions <- Fields.defaulted "substitutions" Map.empty (Common.keyedList substitution) EnteringTogether.substitutions
  creationOrder <- Fields.defaulted "creationOrder" Map.empty (Common.naturalMap PlayerId.Codec.codec (Common.seq CandidateId.Codec.codec)) EnteringTogether.creationOrder
  pure
    EnteringTogether.MkEnteringTogether
      { EnteringTogether.arrivals = arrivals,
        EnteringTogether.minted = minted,
        EnteringTogether.substitutions = substitutions,
        EnteringTogether.creationOrder = creationOrder
      }

-- | One row's answer, keyed by the row.
substitution :: Codec.Codec (CandidateId.CandidateId, (OptionalDecision.OptionalDecision, Maybe ObjectId.ObjectId, Natural.Natural))
substitution = Fields.object $ do
  by <- Fields.required "by" CandidateId.Codec.codec fst
  decision <- Fields.required "decision" OptionalDecision.Codec.codec (\(_, (d, _, _)) -> d)
  copied <- Fields.defaulted "copied" Nothing (Common.maybe ObjectId.Codec.codec) (\(_, (_, c, _)) -> c)
  kind <- Fields.defaulted "kind" 0 Common.natural (\(_, (_, _, k)) -> k)
  pure (by, (decision, copied, kind))
