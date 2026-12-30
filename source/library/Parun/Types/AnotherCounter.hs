{-# LANGUAGE Safe #-}

module Parun.Types.AnotherCounter where

import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep

-- | Who gets another counter, of which kinds, for Parun.Types.Effect's
-- Proliferate: the targets in a slot (CR 122.1, CR 115.1), or CR 701.34a's own
-- chosen recipients.
data AnotherCounter
  = -- | CR 701.34a: proliferate, the permanents that got a counter bound as a group at the slot.
    Proliferated SlotName.SlotName
  | -- | CR 122.1: another of every kind of counter there, each as the step says.
    EachKind SlotStep.SlotStep
  | -- | CR 122.1: another of one kind there, its controller's pick, as the step says.
    ChosenKind SlotStep.SlotStep
  deriving (Eq, Ord, Show)

-- | The slot and step a targeted arm carries.
slotStepOf :: AnotherCounter -> Maybe SlotStep.SlotStep
slotStepOf x = case x of
  Proliferated _ -> Nothing
  EachKind each -> Just each
  ChosenKind chosen -> Just chosen

-- | The slot the targets are read from.
slotOf :: AnotherCounter -> Maybe SlotName.SlotName
slotOf = fmap SlotStep.slot . slotStepOf

-- | The slot the permanents given a counter are bound at.
boundOf :: AnotherCounter -> Maybe SlotName.SlotName
boundOf x = case x of
  Proliferated slot -> Just slot
  EachKind _ -> Nothing
  ChosenKind _ -> Nothing
