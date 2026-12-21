{-# LANGUAGE Safe #-}

module Parun.Codec.PendingSkipEffect where

import qualified Data.Set as Set
import qualified Parun.Codec.ExtraTurn as ExtraTurn
import qualified Parun.Codec.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Codec.Timestamp as Timestamp
import qualified Parun.Codec.TurnMarker as TurnMarker
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.PendingSkipEffect as PendingSkipEffect

codec :: Codec.Codec PendingSkipEffect.PendingSkipEffect
codec =
  Fields.object $
    PendingSkipEffect.MkPendingSkipEffect
      <$> Fields.required "pending" PendingReplacementEffect.codec PendingSkipEffect.pending
      <*> Fields.defaulted "extraTurns" [] (Common.list ExtraTurn.codec) PendingSkipEffect.extraTurns
      <*> Fields.defaulted "turnMarkers" [] (Common.list TurnMarker.codec) PendingSkipEffect.turnMarkers
      <*> Fields.defaulted "replacements" Set.empty (Common.set Timestamp.codec) PendingSkipEffect.replacements
