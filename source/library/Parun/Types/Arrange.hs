{-# LANGUAGE Safe #-}

module Parun.Types.Arrange where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Arrange arm: WHICH cards go back in an
-- order, and WHO states it: the player the instruction addresses (CR 608.2c),
-- not the pile's owner.
data Arrange = MkArrange
  { ref :: ObjectRef.ObjectRef,
    chooser :: PlayerRef.PlayerRef,
    -- | Nothing leaves the cards where they are; an end moves them there, in the chooser's order.
    end :: Maybe LibraryPosition.LibraryPosition,
    -- | CR 608.2c: where the cards arranged are bound for a later instruction, a hand's in the order stated.
    slot :: Maybe SlotName.SlotName,
    -- | ByChoice is the chooser's order (CR 401.4); AtRandom leaves the chooser unasked.
    --
    -- (Parun.PlanechaseSpec's Interplanar Tunnel cases)
    selection :: CardSelection.CardSelection,
    -- | CR 701.24b: whose library is shuffled just before the cards move, these left out of it.
    --
    -- Read only beside an end (Parun.EffectLintSpec).
    shuffleFirst :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
