{-# LANGUAGE Safe #-}

module Parun.Codec.KeptNote where

import qualified Parun.Codec.Quantity as Quantity
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.KeptNote as KeptNote

codec :: Codec.Codec KeptNote.KeptNote
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Number" Quantity.codec KeptNote.Number (\x -> case x of KeptNote.Number y -> Just y; _ -> Nothing),
      Arm.nullary "ChosenName" KeptNote.ChosenName,
      Arm.payload "CreatureTypeOf" SlotName.codec KeptNote.CreatureTypeOf (\x -> case x of KeptNote.CreatureTypeOf y -> Just y; _ -> Nothing),
      Arm.optionalPayload "TwoColors" SlotName.codec KeptNote.TwoColors (\x -> case x of KeptNote.TwoColors y -> Just y; _ -> Nothing)
    ]

tagOf :: KeptNote.KeptNote -> String
tagOf x = case x of
  KeptNote.Number {} -> "Number"
  KeptNote.ChosenName {} -> "ChosenName"
  KeptNote.CreatureTypeOf {} -> "CreatureTypeOf"
  KeptNote.TwoColors {} -> "TwoColors"
