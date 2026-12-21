{-# LANGUAGE Safe #-}

module Parun.Codec.SkipPhase where

import qualified Parun.Codec.Duration as Duration
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SkipWindow as SkipWindow
import qualified Parun.Codec.Uses as Uses
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Duration as Duration.Type
import qualified Parun.Types.SkipPhase as SkipPhase
import qualified Parun.Types.Uses as Uses.Type

-- | A bare object keyed by the record's field names. The tag that picks it is
-- written by Parun.Codec.Effect's SkipPhase arm. `uses` and `duration` default
-- to CR 614.10a's "next" occurrence, whenever it comes, and `count` to one.
codec :: Codec.Codec SkipPhase.SkipPhase
codec =
  Fields.object $
    SkipPhase.MkSkipPhase
      <$> Fields.required "player" PlayerRef.codec SkipPhase.player
      <*> Fields.required "selector" SkipWindow.codec SkipPhase.selector
      <*> Fields.defaulted "uses" Uses.Type.Once Uses.codec SkipPhase.uses
      <*> Fields.defaulted "duration" Duration.Type.Indefinite Duration.codec SkipPhase.duration
      <*> Fields.defaulted "count" SkipPhase.defaultCount Quantity.codec SkipPhase.count
