{-# LANGUAGE Safe #-}

module Parun.Codec.EnclosingEvent where

import qualified Data.Set as Set
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.DestructionCause as DestructionCause
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EnclosingEvent as EnclosingEvent

-- | An object keyed by the record's field names, over the codec of the board
-- it holds. Runtime-only.
codec :: (Typeable.Typeable state) => Codec.Codec state -> Codec.Codec (EnclosingEvent.EnclosingEvent state)
codec state =
  Fields.object $
    EnclosingEvent.MkEnclosingEvent
      <$> Fields.required "board" state EnclosingEvent.board
      <*> Fields.required "cause" DestructionCause.codec EnclosingEvent.cause
      <*> Fields.defaulted "departed" Set.empty (Common.set ObjectId.codec) EnclosingEvent.departed
