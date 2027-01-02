{-# LANGUAGE Safe #-}

module Parun.Codec.NoteTally where

import qualified Parun.Codec.NoteFold as NoteFold
import qualified Parun.Codec.NoteList as NoteList
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.NoteTally as NoteTally

-- | The tag that picks it is Parun.Codec.Quantity's "NoteTally".
codec :: Codec.Codec NoteTally.NoteTally
codec =
  Fields.object $
    NoteTally.MkNoteTally
      <$> Fields.required "player" PlayerRef.codec NoteTally.player
      <*> Fields.required "list" NoteList.codec NoteTally.list
      <*> Fields.required "fold" NoteFold.codec NoteTally.fold
