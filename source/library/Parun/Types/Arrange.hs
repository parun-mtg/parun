{-# LANGUAGE Safe #-}

module Parun.Types.Arrange where

import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.LibraryPosition as LibraryPosition
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's Arrange arm: WHICH cards go
-- back in an order, and WHO states it. The chooser is the player the
-- instruction addresses (CR 608.2c), not the pile's owner: Cruel Fate's
-- caster orders the opponent's cards (Portent's ruling), and Tahngarth's
-- Glare's "that player ... puts them back in any order" names the opponent.
-- Parun.Types.ChosenCardFromAmong's chooser is the same PlayerRef.
data Arrange = MkArrange
  { ref :: ObjectRef.ObjectRef,
    chooser :: PlayerRef.PlayerRef,
    -- | Nothing leaves the cards at the positions they occupy (Ponder); an end
    -- moves them there, in the chooser's order -- Pools of Becoming's "put the
    -- revealed cards on the bottom of your planar deck in any order".
    end :: Maybe LibraryPosition.LibraryPosition,
    -- | CR 608.2c: where the cards arranged are bound for a later instruction,
    -- Interplanar Tunnel's "the rest" excluding the plane put on top; Nothing
    -- binds none.
    slot :: Maybe SlotName.SlotName,
    -- | ByChoice is the chooser's order (CR 401.4); AtRandom is text stating
    -- "in a random order", which leaves the chooser unasked. Proved by the
    -- Interplanar Tunnel scenarios.
    selection :: CardSelection.CardSelection,
    -- | The library shuffled just before the cards move, the cards themselves
    -- left out of it as CR 701.24b leaves a search's find out: Lim-Dûl's
    -- Vault's "Then shuffle and put the last cards you looked at this way on
    -- top in any order" (its 2007-09-16 ruling, "shuffle the rest of your
    -- library"). Nothing shuffles nothing. Read only beside an end;
    -- Parun.EffectLintSpec rejects one without.
    shuffleFirst :: Maybe PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
