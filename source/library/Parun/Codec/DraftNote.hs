{-# LANGUAGE Safe #-}

module Parun.Codec.DraftNote where

import qualified Data.Set as Set
import qualified Parun.Codec.CardName as CardName
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.PlayerId as PlayerId
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardName as CardName.Type
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Keyword as Keyword.Type

codec :: Codec.Codec DraftNote.DraftNote
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Number" Common.natural DraftNote.Number (\x -> case x of DraftNote.Number y -> Just y; _ -> Nothing),
      Arm.payload "Color" Color.codec DraftNote.Color (\x -> case x of DraftNote.Color y -> Just y; _ -> Nothing),
      Arm.payload "Name" CardName.codec DraftNote.Name (\x -> case x of DraftNote.Name y -> Just y; _ -> Nothing),
      Arm.payload "CreatureType" Subtype.codec DraftNote.CreatureType (\x -> case x of DraftNote.CreatureType y -> Just y; _ -> Nothing),
      Arm.payload "Player" PlayerId.codec DraftNote.Player (\x -> case x of DraftNote.Player y -> Just y; _ -> Nothing),
      Arm.payload "Removed" removedCodec (uncurry DraftNote.Removed) (\x -> case x of DraftNote.Removed name keywords -> Just (name, keywords); _ -> Nothing)
    ]

removedCodec :: Codec.Codec (CardName.Type.CardName, Set.Set Keyword.Type.Keyword)
removedCodec =
  Fields.object $
    (,)
      <$> Fields.required "card" CardName.codec fst
      <*> Fields.defaulted "keywords" Set.empty (Common.set Keyword.codec) snd

tagOf :: DraftNote.DraftNote -> String
tagOf x = case x of
  DraftNote.Number {} -> "Number"
  DraftNote.Color {} -> "Color"
  DraftNote.Name {} -> "Name"
  DraftNote.CreatureType {} -> "CreatureType"
  DraftNote.Player {} -> "Player"
  DraftNote.Removed {} -> "Removed"
