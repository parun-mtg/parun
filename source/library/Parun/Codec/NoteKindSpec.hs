{-# LANGUAGE Safe #-}

module Parun.Codec.NoteKindSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.NoteKind as NoteKind
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ArtistInitials as ArtistInitials
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.KeptNote as KeptNote
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.NoteKind" $ do
  Spec.it s "ManaSpent" $
    CommonSpec.assertCodec
      s
      NoteKind.codec
      NoteKind.ManaSpent
      " {\"type\":\"ManaSpent\"} "
  Spec.it s "Number" $
    CommonSpec.assertCodec
      s
      NoteKind.codec
      (NoteKind.Number (Quantity.LifeTotal (PlayerRef.Relative PlayerRelation.You)) Nothing)
      " {\"type\":\"Number\",\"value\":{\"quantity\":{\"type\":\"LifeTotal\",\"value\":{\"type\":\"Relative\",\"value\":\"You\"}}}} "
  Spec.it s "Number for a player" $
    CommonSpec.assertCodec
      s
      NoteKind.codec
      (NoteKind.Number (Quantity.Literal 19) (Just (PlayerRef.Relative PlayerRelation.You)))
      " {\"type\":\"Number\",\"value\":{\"for\":{\"type\":\"Relative\",\"value\":\"You\"},\"quantity\":{\"type\":\"Literal\",\"value\":19}}} "
  Spec.it s "ArtistInitials" $
    CommonSpec.assertCodec
      s
      NoteKind.codec
      (NoteKind.ArtistInitials (ArtistInitials.MkArtistInitials (SlotName.MkSlotName (Text.pack "thatSpell")) (SlotName.MkSlotName (Text.pack "letters"))))
      " {\"type\":\"ArtistInitials\",\"value\":{\"new\":\"letters\",\"object\":\"thatSpell\"}} "
  Spec.it s "InGame" $
    CommonSpec.assertCodec
      s
      NoteKind.codec
      (NoteKind.InGame (CardName.MkCardName (Text.pack "The Keeper of Favorite Cards")) KeptNote.ChosenName)
      " {\"type\":\"InGame\",\"value\":{\"card\":\"The Keeper of Favorite Cards\",\"note\":{\"type\":\"ChosenName\"}}} "
