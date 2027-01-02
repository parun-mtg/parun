{-# LANGUAGE Safe #-}

module Parun.Codec.NoteListSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NoteList as NoteList
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.NotePeriod as NotePeriod

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NoteList" $ do
  Spec.it s "the draft elided" $
    CommonSpec.assertCodec
      s
      NoteList.codec
      (NoteList.MkNoteList (CardName.MkCardName (Text.pack "Regicide")) NotePeriod.Draft)
      " {\"card\":\"Regicide\"} "
  Spec.it s "the game" $
    CommonSpec.assertCodec
      s
      NoteList.codec
      (NoteList.MkNoteList (CardName.MkCardName (Text.pack "Champion of the Hareish")) NotePeriod.Game)
      " {\"card\":\"Champion of the Hareish\",\"during\":\"Game\"} "
