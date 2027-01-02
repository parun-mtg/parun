{-# LANGUAGE Safe #-}

module Parun.Codec.NoteTallySpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NoteTally as NoteTally
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.NoteFold as NoteFold
import qualified Parun.Types.NoteList as NoteList
import qualified Parun.Types.NotePeriod as NotePeriod
import qualified Parun.Types.NoteTally as NoteTally
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

spec :: (Stack.HasCallStack, Monad m) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NoteTally" $ do
  Spec.it s "MkNoteTally" $
    CommonSpec.assertCodec
      s
      NoteTally.codec
      ( NoteTally.MkNoteTally
          { NoteTally.player = PlayerRef.Relative PlayerRelation.You,
            NoteTally.list = NoteList.MkNoteList (CardName.MkCardName (Text.pack "Lurking Automaton")) NotePeriod.Draft,
            NoteTally.fold = NoteFold.Highest
          }
      )
      " {\"player\":{\"type\":\"Relative\",\"value\":\"You\"},\"list\":{\"card\":\"Lurking Automaton\"},\"fold\":\"Highest\"} "
