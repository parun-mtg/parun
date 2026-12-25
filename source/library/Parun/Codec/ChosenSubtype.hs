{-# LANGUAGE Safe #-}

module Parun.Codec.ChosenSubtype where

import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChosenSubtype as ChosenSubtype

-- | A bare object keyed by the record's field names. Runtime-only, as
-- Parun.Codec.Voted is.
codec :: Codec.Codec ChosenSubtype.ChosenSubtype
codec =
  Fields.object $
    ChosenSubtype.MkChosenSubtype
      <$> Fields.required "chooser" PlayerId.codec ChosenSubtype.chooser
      <*> Fields.required "subtype" Subtype.codec ChosenSubtype.subtype
