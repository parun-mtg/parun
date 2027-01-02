{-# LANGUAGE Safe #-}

module Parun.Codec.NoteKind where

import qualified Parun.Codec.ArtistInitials as ArtistInitials
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.KeptNote as KeptNote
import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardName as CardName.Type
import qualified Parun.Types.KeptNote as KeptNote.Type
import qualified Parun.Types.NoteKind as NoteKind
import qualified Parun.Types.PlayerRef as PlayerRef.Type
import qualified Parun.Types.Quantity as Quantity.Type

codec :: Codec.Codec NoteKind.NoteKind
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "ManaSpent" NoteKind.ManaSpent,
      Arm.payload "Number" number (uncurry NoteKind.Number) (\x -> case x of NoteKind.Number y z -> Just (y, z); _ -> Nothing),
      Arm.payload "ArtistInitials" ArtistInitials.codec NoteKind.ArtistInitials (\x -> case x of NoteKind.ArtistInitials y -> Just y; _ -> Nothing),
      Arm.payload "InGame" inGame (uncurry NoteKind.InGame) (\x -> case x of NoteKind.InGame y z -> Just (y, z); _ -> Nothing)
    ]

-- | The "for" key elided at Nothing, CR 607.2e's replacing note.
number :: Codec.Codec (Quantity.Type.Quantity, Maybe PlayerRef.Type.PlayerRef)
number =
  Fields.object $
    (,)
      <$> Fields.required "quantity" Quantity.codec fst
      <*> Fields.defaulted "for" Nothing (Common.maybe PlayerRef.codec) snd

inGame :: Codec.Codec (CardName.Type.CardName, KeptNote.Type.KeptNote)
inGame =
  Fields.object $
    (,)
      <$> Fields.required "card" CardName.codec fst
      <*> Fields.required "note" KeptNote.codec snd

tagOf :: NoteKind.NoteKind -> String
tagOf x = case x of
  NoteKind.ManaSpent {} -> "ManaSpent"
  NoteKind.Number {} -> "Number"
  NoteKind.ArtistInitials {} -> "ArtistInitials"
  NoteKind.InGame {} -> "InGame"
