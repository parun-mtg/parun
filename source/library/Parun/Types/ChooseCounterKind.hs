{-# LANGUAGE Safe #-}

module Parun.Types.ChooseCounterKind where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 608.2d: a kind of counter chosen before any is placed, bound as one
-- counter of it (Binding.kinds) for a later instruction to put.
--
-- The chooser is one seat, by default the resolving controller (CR 608.2c). A
-- ref naming no seat skips the instruction (CR 101.3).
data ChooseCounterKind = MkChooseCounterKind
  { slot :: SlotName.SlotName,
    -- | The kinds offered, or for Nothing every kind a printed card refers to (CounterKinds.printed).
    among :: Maybe (NonEmpty.NonEmpty (CounterKind.CounterKind Keyword.Keyword)),
    chooser :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
