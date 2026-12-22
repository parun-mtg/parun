{-# LANGUAGE Safe #-}

module Parun.Codec.ProducedType where

import qualified Parun.Codec.ManaType as ManaType
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.ProducedType as ProducedType

codec :: Codec.Codec ProducedType.ProducedType
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "OfType" ManaType.codec ProducedType.OfType (\x -> case x of ProducedType.OfType y -> Just y; _ -> Nothing),
      Arm.payload "OfSlot" SlotName.codec ProducedType.OfSlot (\x -> case x of ProducedType.OfSlot y -> Just y; _ -> Nothing)
    ]

tagOf :: ProducedType.ProducedType -> String
tagOf x = case x of
  ProducedType.OfType {} -> "OfType"
  ProducedType.OfSlot {} -> "OfSlot"
