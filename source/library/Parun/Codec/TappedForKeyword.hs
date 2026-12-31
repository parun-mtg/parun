{-# LANGUAGE Safe #-}

module Parun.Codec.TappedForKeyword where

import qualified Parun.Codec.ObjectId as ObjectId
import qualified Parun.Codec.TapKeyword as TapKeyword
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.TappedForKeyword as TappedForKeyword

-- | A bare object keyed by the record's field names. Runtime-only: GameEvent
-- serialises transcripts, never card data.
codec :: Codec.Codec TappedForKeyword.TappedForKeyword
codec =
  Fields.object $
    TappedForKeyword.MkTappedForKeyword
      <$> Fields.required "keyword" TapKeyword.codec TappedForKeyword.keyword
      <*> Fields.required "permanent" ObjectId.codec TappedForKeyword.permanent
      <*> Fields.required "creature" ObjectId.codec TappedForKeyword.creature
