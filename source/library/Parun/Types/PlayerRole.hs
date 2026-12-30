{-# LANGUAGE Safe #-}

module Parun.Types.PlayerRole where

import qualified Parun.Types.SoleDesignation as SoleDesignation

-- | Which seats a role names, rather than a relation to "you".
data PlayerRole
  = -- | CR 102.1 / 805.4a: the active player, or every member of the active team.
    Active
  | -- | CR 506.2 / 508.5: the defending player.
    Defending
  | -- | CR 726.3 / 727.3: the one player who has this designation, nobody while no one does.
    Holding SoleDesignation.SoleDesignation
  deriving (Eq, Ord, Show)
