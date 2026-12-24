{-# LANGUAGE Safe #-}

module Parun.Codec.HeldBoard where

import qualified Data.Typeable as Typeable
import qualified Parun.Codec.PendingTrigger as PendingTrigger
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.HeldBoard as HeldBoard

-- | An object keyed by the record's field names, over the codec of the board
-- it holds. Runtime-only.
codec :: (Typeable.Typeable state) => Codec.Codec state -> Codec.Codec (HeldBoard.HeldBoard state)
codec state =
  Fields.object $
    HeldBoard.MkHeldBoard
      <$> Fields.required "board" state HeldBoard.board
      <*> Fields.required "armed" (Common.list PendingTrigger.codec) HeldBoard.armed
