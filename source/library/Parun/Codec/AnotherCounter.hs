{-# LANGUAGE Safe #-}

module Parun.Codec.AnotherCounter where

import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.SlotStep as SlotStep
import qualified Parun.JsonCodec.Arm as Arm
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Types.AnotherCounter as AnotherCounter

-- | Each arm tagged, its payload the slot-and-step record or the bound slot.
codec :: Codec.Codec AnotherCounter.AnotherCounter
codec =
  Arm.tagged
    tagOf
    [ Arm.payload "Proliferated" SlotName.codec AnotherCounter.Proliferated (\x -> case x of AnotherCounter.Proliferated y -> Just y; _ -> Nothing),
      Arm.payload "EachKind" SlotStep.codec AnotherCounter.EachKind (\x -> case x of AnotherCounter.EachKind y -> Just y; _ -> Nothing),
      Arm.payload "ChosenKind" SlotStep.codec AnotherCounter.ChosenKind (\x -> case x of AnotherCounter.ChosenKind y -> Just y; _ -> Nothing)
    ]

tagOf :: AnotherCounter.AnotherCounter -> String
tagOf x = case x of
  AnotherCounter.Proliferated {} -> "Proliferated"
  AnotherCounter.EachKind {} -> "EachKind"
  AnotherCounter.ChosenKind {} -> "ChosenKind"
