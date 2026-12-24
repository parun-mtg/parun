{-# LANGUAGE Safe #-}

module Parun.Codec.ExileLink where

import qualified Data.Set as Set
import qualified Parun.Codec.AbilityName as AbilityName
import qualified Parun.Codec.Acquisition as Acquisition
import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.ExileLink as ExileLink

-- | An object keyed by the record's field names; "ability" defaults to Nothing,
-- the unnamed exiling ability, "acquisition" to Own, the abilities the
-- source has of its own, "chosen" to false, and "tokens" and "copies" to none.
codec :: Codec.Codec ExileLink.ExileLink
codec =
  Fields.object $
    ExileLink.MkExileLink
      <$> Fields.required "source" ObjectId.codec ExileLink.source
      <*> Fields.defaulted "ability" Nothing (Common.maybe AbilityName.codec) ExileLink.ability
      <*> Fields.defaulted "acquisition" Acquisition.Own Acquisition.codec ExileLink.acquisition
      <*> Fields.defaulted "chosen" False Common.boolean ExileLink.chosen
      <*> Fields.defaulted "controller" Nothing (Common.maybe PlayerId.codec) ExileLink.controller
      <*> Fields.defaulted "tokens" Set.empty (Common.set ObjectId.codec) ExileLink.tokens
      <*> Fields.defaulted "copies" Set.empty (Common.set ObjectId.codec) ExileLink.copies
