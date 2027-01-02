{-# LANGUAGE Safe #-}

module Parun.Codec.ChangeCommander where

import qualified Parun.Codec.CommanderChange as CommanderChange
import qualified Parun.Codec.ObjectRef as ObjectRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChangeCommander as ChangeCommander
import qualified Parun.Types.CommanderChange as CommanderChange

codec :: Codec.Codec ChangeCommander.ChangeCommander
codec =
  Fields.object $
    ChangeCommander.MkChangeCommander
      <$> Fields.required "objects" ObjectRef.codec ChangeCommander.objects
      <*> Fields.defaulted "change" CommanderChange.Joins CommanderChange.codec ChangeCommander.change
