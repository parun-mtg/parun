{-# LANGUAGE Safe #-}

module Parun.Codec.ActedOn where

import qualified Parun.Codec.Actor as Actor
import qualified Parun.Codec.PairedAction as PairedAction
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ActedOn as ActedOn

-- | A bare object keyed by the record's field names.
codec :: Codec.Codec ActedOn.ActedOn
codec =
  Fields.object $
    ActedOn.MkActedOn
      <$> Fields.required "action" PairedAction.codec ActedOn.action
      <*> Fields.required "actor" Actor.codec ActedOn.actor
