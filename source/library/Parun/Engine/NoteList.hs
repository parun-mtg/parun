{-# LANGUAGE Safe #-}

-- | CR 905.2b: reading the lists of notes a player keeps.
module Parun.Engine.NoteList where

import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.NotePeriod as NotePeriod
import qualified Parun.Types.Player as Player
import qualified Parun.Types.PlayerId as PlayerId

-- | The lists a player keeps for this game, with what is secret on them or without.
gameNotesOf :: Bool -> Player.Player -> Map.Map CardName.CardName (Seq.Seq DraftNote.DraftNote)
gameNotesOf privy player =
  if privy then Map.unionWith (<>) (Player.gameNotes player) (Player.secretNotes player) else Player.gameNotes player

-- | What is on this player's list, oldest first.
notesOn :: Map.Map PlayerId.PlayerId Player.Player -> PlayerId.PlayerId -> NoteList.NoteList -> Seq.Seq DraftNote.DraftNote
notesOn players pid (NoteList.MkNoteList card during) =
  let lists = case during of
        NotePeriod.Draft -> Player.draftNotes
        NotePeriod.Game -> gameNotesOf True
   in maybe Seq.empty (Map.findWithDefault Seq.empty card . lists) (Map.lookup pid players)

-- | The colours on this player's list.
colorsOn :: Map.Map PlayerId.PlayerId Player.Player -> PlayerId.PlayerId -> NoteList.NoteList -> Set.Set Color.Color
colorsOn players pid list = Set.fromList $ do
  DraftNote.Color color <- Foldable.toList (notesOn players pid list)
  pure color
