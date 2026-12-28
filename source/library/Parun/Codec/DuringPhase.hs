{-# LANGUAGE Safe #-}

module Parun.Codec.DuringPhase where

import qualified Parun.Codec.PhaseSelector as PhaseSelector
import qualified Parun.Codec.TurnScope as TurnScope
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DuringPhase as DuringPhase

-- | The window is a PhaseSelector, so a rider naming a step nests it inside
-- that type's own `Step` tag. A bare phase is not accepted: two spellings of
-- one window is what Parun.Types.PhaseSelector exists to prevent.
codec :: Codec.Codec DuringPhase.DuringPhase
codec =
  Fields.object $
    DuringPhase.MkDuringPhase
      <$> Fields.required "window" PhaseSelector.codec DuringPhase.window
      <*> Fields.required "scope" TurnScope.codec DuringPhase.scope
