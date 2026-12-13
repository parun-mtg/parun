{-# LANGUAGE Safe #-}

module Parun.Codec.NoteKind where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.NoteKind as NoteKind

codec :: Codec.Codec NoteKind.NoteKind
codec =
  Arm.tagged
    tagOf
    [ Arm.nullary "ManaSpent" NoteKind.ManaSpent,
      Arm.payload "Number" Quantity.codec NoteKind.Number (\x -> case x of NoteKind.Number y -> Just y; _ -> Nothing)
    ]

tagOf :: NoteKind.NoteKind -> String
tagOf x = case x of
  NoteKind.ManaSpent {} -> "ManaSpent"
  NoteKind.Number {} -> "Number"
