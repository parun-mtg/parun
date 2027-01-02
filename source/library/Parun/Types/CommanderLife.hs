{-# LANGUAGE Safe #-}

module Parun.Types.CommanderLife where

import qualified Data.Set as Set
import qualified Parun.Types.Color as Color
import qualified Parun.Types.StartingLifeChange as StartingLifeChange

-- | CR 103.4 / 903.4: what a card does to your starting life total if it is
-- your commander and your deck's colour identity is the one it names, if any.
data CommanderLife = MkCommanderLife
  { -- | The deck's colour identity, exactly, or Nothing for any (docs/decisions/what-a-decks-color-identity-is-without-a-commander.md).
    identity :: Maybe (Set.Set Color.Color),
    change :: StartingLifeChange.StartingLifeChange
  }
  deriving (Eq, Ord, Show)
