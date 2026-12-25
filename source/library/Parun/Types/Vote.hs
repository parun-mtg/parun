{-# LANGUAGE Safe #-}

module Parun.Types.Vote where

import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.VoteChoices as VoteChoices

-- | The payload of Parun.Types.Effect's Vote arm (CR 701.38a): each player,
-- starting with @starter@ and proceeding in turn order, chooses one of the
-- listed choices, and what the tally decides depends on which kind of choice
-- the card listed (Parun.Types.VoteChoices).
data Vote = MkVote
  { -- | CR 701.38a's "specified player", the seat the vote starts with.
    starter :: PlayerRef.PlayerRef,
    -- | CR 701.38b: the listed choices.
    choices :: VoteChoices.VoteChoices,
    -- | Whether each ballot is shown only to its voter, and to a player an
    -- effect had choose it (Illusion of Choice), until every ballot is revealed
    -- at once: secret council's card text; the ability word has no
    -- rules meaning (CR 207.2c).
    secret :: Bool,
    -- | Whether a voter may cast no ballot: Vault 11: Voter's Dilemma's "votes
    -- for up to one creature", card text overriding rule 701.38a's "chooses one"
    -- (CR 101.1).
    upToOne :: Bool
  }
  deriving (Eq, Ord, Show)
