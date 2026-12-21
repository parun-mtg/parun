{-# LANGUAGE Safe #-}

module Parun.Codec.Mentored where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.Mentored as Mentored

-- | A bare object keyed by the record's field names, replacing the two-element
-- array this payload used to be. Runtime-only: GameEvent serialises transcripts,
-- never card data.
codec :: Codec.Codec Mentored.Mentored
codec =
  Fields.object $
    Mentored.MkMentored
      <$> Fields.required "mentor" ObjectId.codec Mentored.mentor
      <*> Fields.required "mentored" ObjectId.codec Mentored.mentored
