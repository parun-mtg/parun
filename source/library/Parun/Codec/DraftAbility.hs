{-# LANGUAGE Safe #-}

module Parun.Codec.DraftAbility where

import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.DraftAbility as DraftAbility

codec :: Codec.Codec DraftAbility.DraftAbility
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "FaceUp" DraftAbility.FaceUp,
      Arm.nullary "NoteCount" DraftAbility.NoteCount,
      Arm.nullary "NotePasser" DraftAbility.NotePasser,
      Arm.nullary "NoteColors" DraftAbility.NoteColors,
      Arm.nullary "NoteNextCard" DraftAbility.NoteNextCard,
      Arm.nullary "LookAtNextCard" DraftAbility.LookAtNextCard,
      Arm.nullary "GuessNextCard" DraftAbility.GuessNextCard,
      Arm.nullary "AddPack" DraftAbility.AddPack,
      Arm.nullary "NoteName" DraftAbility.NoteName,
      Arm.nullary "NoteCreatureName" DraftAbility.NoteCreatureName,
      Arm.nullary "NoteCreatureTypes" DraftAbility.NoteCreatureTypes,
      Arm.nullary "RemoveFaceDown" DraftAbility.RemoveFaceDown,
      Arm.nullary "RemoveFaceUp" DraftAbility.RemoveFaceUp,
      Arm.nullary "DraftAnotherForThis" DraftAbility.DraftAnotherForThis,
      Arm.nullary "DraftAnotherForNextPack" DraftAbility.DraftAnotherForNextPack,
      Arm.nullary "DraftWholePack" DraftAbility.DraftWholePack,
      Arm.payload "DraftAtRandom" Common.natural DraftAbility.DraftAtRandom (\x -> case x of DraftAbility.DraftAtRandom y -> Just y; _ -> Nothing),
      Arm.nullary "TakeLastCards" DraftAbility.TakeLastCards,
      Arm.nullary "LookAtPack" DraftAbility.LookAtPack,
      Arm.nullary "LookAtPlayersNextCard" DraftAbility.LookAtPlayersNextCard,
      Arm.nullary "Exchange" DraftAbility.Exchange
    ]

tagOf :: DraftAbility.DraftAbility -> String
tagOf x = case x of
  DraftAbility.FaceUp -> "FaceUp"
  DraftAbility.NoteCount -> "NoteCount"
  DraftAbility.NotePasser -> "NotePasser"
  DraftAbility.NoteColors -> "NoteColors"
  DraftAbility.NoteNextCard -> "NoteNextCard"
  DraftAbility.LookAtNextCard -> "LookAtNextCard"
  DraftAbility.GuessNextCard -> "GuessNextCard"
  DraftAbility.AddPack -> "AddPack"
  DraftAbility.NoteName -> "NoteName"
  DraftAbility.NoteCreatureName -> "NoteCreatureName"
  DraftAbility.NoteCreatureTypes -> "NoteCreatureTypes"
  DraftAbility.RemoveFaceDown -> "RemoveFaceDown"
  DraftAbility.RemoveFaceUp -> "RemoveFaceUp"
  DraftAbility.DraftAnotherForThis -> "DraftAnotherForThis"
  DraftAbility.DraftAnotherForNextPack -> "DraftAnotherForNextPack"
  DraftAbility.DraftWholePack -> "DraftWholePack"
  DraftAbility.DraftAtRandom {} -> "DraftAtRandom"
  DraftAbility.TakeLastCards -> "TakeLastCards"
  DraftAbility.LookAtPack -> "LookAtPack"
  DraftAbility.LookAtPlayersNextCard -> "LookAtPlayersNextCard"
  DraftAbility.Exchange -> "Exchange"
