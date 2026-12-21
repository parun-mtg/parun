{-# LANGUAGE Safe #-}

module Parun.Codec.ChangeWord where

import qualified Parun.Codec.TextWord as TextWord
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.ChangeWord as ChangeWord

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be (#1464).
codec :: Codec.Codec ChangeWord.ChangeWord
codec =
  Fields.object $
    ChangeWord.MkChangeWord
      <$> Fields.required "from" TextWord.codec ChangeWord.from
      <*> Fields.required "to" TextWord.codec ChangeWord.to
