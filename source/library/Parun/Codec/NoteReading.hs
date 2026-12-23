{-# LANGUAGE Safe #-}

module Parun.Codec.NoteReading where

import qualified Parun.Codec.PlayerRef as PlayerRef
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.NoteReading as NoteReading

codec :: Codec.Codec NoteReading.NoteReading
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "Latest" NoteReading.Latest,
      Arm.payload "TotalFor" PlayerRef.codec NoteReading.TotalFor (\x -> case x of NoteReading.TotalFor y -> Just y; _ -> Nothing),
      Arm.nullary "GreatestThisTurn" NoteReading.GreatestThisTurn
    ]

tagOf :: NoteReading.NoteReading -> String
tagOf x = case x of
  NoteReading.Latest -> "Latest"
  NoteReading.TotalFor {} -> "TotalFor"
  NoteReading.GreatestThisTurn -> "GreatestThisTurn"
