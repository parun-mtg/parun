{-# LANGUAGE Safe #-}

module Parun.Codec.OwedDraw where

import qualified Data.Set as Set
import qualified Parun.Codec.CandidateId as CandidateId
import qualified Parun.Codec.Cause as Cause
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.OwedDraw as OwedDraw

codec :: Codec.Codec OwedDraw.OwedDraw
codec =
  Fields.object $
    OwedDraw.MkOwedDraw
      <$> Fields.required "player" PlayerId.codec OwedDraw.player
      <*> Fields.required "count" Common.natural OwedDraw.count
      <*> Fields.defaulted "cause" Nothing (Common.maybe Cause.codec) OwedDraw.cause
      <*> Fields.defaulted "spent" Set.empty (Common.set CandidateId.codec) OwedDraw.spent
