{-# LANGUAGE Safe #-}

module Parun.Codec.NoteList where

import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.NotePeriod as NotePeriod
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.NotePeriod as NotePeriod.Type

-- | The "during" key elided at the draft.
codec :: Codec.Codec NoteList.NoteList
codec =
  Fields.object $
    NoteList.MkNoteList
      <$> Fields.required "card" CardName.codec NoteList.card
      <*> Fields.defaulted "during" NotePeriod.Type.Draft NotePeriod.codec NoteList.during
