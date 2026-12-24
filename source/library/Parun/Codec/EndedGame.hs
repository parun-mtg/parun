{-# LANGUAGE Safe #-}

module Parun.Codec.EndedGame where

import qualified Parun.Codec.LoggedEvent as LoggedEvent
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EndedGame as EndedGame

-- | A bare object keyed by the record's field names. Runtime-only, as
-- Parun.Codec.PastTurn is.
codec :: Codec.Codec EndedGame.EndedGame
codec =
  Fields.object $
    EndedGame.MkEndedGame
      <$> Fields.required "game" Common.natural EndedGame.game
      <*> Fields.required "turn" Common.natural EndedGame.turn
      <*> Fields.required "events" (Common.seq LoggedEvent.codec) EndedGame.events
