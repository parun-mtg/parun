{-# LANGUAGE Safe #-}

module Parun.Codec.ReturnWatch where

import qualified Parun.Codec.EntryLink as EntryLink
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.ReturnEnding as ReturnEnding
import qualified Parun.Codec.Zone as Zone
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ReturnWatch as ReturnWatch

codec :: Codec.Codec ReturnWatch.ReturnWatch
codec =
  Fields.object $
    ReturnWatch.MkReturnWatch
      <$> Fields.required "ending" ReturnEnding.codec ReturnWatch.ending
      <*> Fields.required "zone" Zone.codec ReturnWatch.zone
      <*> Fields.required "link" EntryLink.codec ReturnWatch.link
      <*> Fields.required "putter" PlayerId.codec ReturnWatch.putter
