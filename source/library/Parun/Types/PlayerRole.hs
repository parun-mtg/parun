{-# LANGUAGE Safe #-}

module Parun.Types.PlayerRole where

import qualified Parun.Types.SoleDesignation as SoleDesignation

-- | Which seats a role names: the player(s) a filter or a player choice asks
-- for by role rather than by relation to "you".
data PlayerRole
  = -- | CR 102.1 / 805.4a: the active player, or every member of the active team
    -- under the shared team turns option.
    Active
  | -- | CR 506.2 / 508.5: the defending player.
    Defending
  | -- | CR 726.3 / 727.3: the one player who has this designation, nobody while no one does (Azure Fleet Admiral).
    Holding SoleDesignation.SoleDesignation
  deriving (Eq, Ord, Show)
