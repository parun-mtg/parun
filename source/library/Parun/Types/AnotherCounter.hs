{-# LANGUAGE Safe #-}

module Parun.Types.AnotherCounter where

import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SlotStep as SlotStep

-- | Which kinds the targets in a slot each get one more counter of, or one
-- fewer, for Parun.Types.Effect's targeted Proliferate (CR 122.1, CR 115.1).
data AnotherCounter
  = -- | Powerful Broker's "for each kind of counter on target permanent or player": every kind there, each as the step says (CR 122.1).
    EachKind SlotStep.SlotStep
  | -- | Animation Module's "choose a counter on target permanent or player": one of a kind its controller picks among those there, as the step says (CR 122.1).
    ChosenKind SlotStep.SlotStep
  deriving (Eq, Ord, Show)

-- | The slot and step either arm carries.
slotStepOf :: AnotherCounter -> SlotStep.SlotStep
slotStepOf x = case x of
  EachKind each -> each
  ChosenKind chosen -> chosen

-- | The slot the targets are read from.
slotOf :: AnotherCounter -> SlotName.SlotName
slotOf = SlotStep.slot . slotStepOf
