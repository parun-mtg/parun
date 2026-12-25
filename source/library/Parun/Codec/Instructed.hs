{-# LANGUAGE Safe #-}

module Parun.Codec.Instructed where

import qualified Parun.Codec.InstructedAct as InstructedAct
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Instructed as Instructed

-- | A bare object keyed by the record's field names. Runtime-only: GameEvent
-- serialises transcripts, never card data.
codec :: Codec.Codec Instructed.Instructed
codec =
  Fields.object $
    Instructed.MkInstructed
      <$> Fields.required "act" InstructedAct.codec Instructed.act
      <*> Fields.defaulted "player" Nothing (Common.maybe PlayerId.codec) Instructed.player
      <*> Fields.required "object" ObjectId.codec Instructed.object
