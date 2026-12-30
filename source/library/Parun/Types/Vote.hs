{-# LANGUAGE Safe #-}

module Parun.Types.Vote where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.VoteChoices as VoteChoices

-- | CR 701.38a: each player, starting with @starter@ and proceeding in turn
-- order, chooses one of the listed choices.
data Vote = MkVote
  { -- | CR 701.38a's "specified player", the seat the vote starts with.
    starter :: PlayerRef.PlayerRef,
    -- | CR 701.38b: the listed choices.
    choices :: VoteChoices.VoteChoices,
    -- | Whether each ballot is shown only to its voter, and its chooser, until all are revealed.
    secret :: Bool,
    -- | CR 101.1: whether a voter may cast no ballot, "votes for up to one".
    upToOne :: Bool
  }
  deriving (Eq, Ord, Show)
