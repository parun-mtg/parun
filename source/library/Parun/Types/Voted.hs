{-# LANGUAGE Safe #-}

module Parun.Types.Voted where

import qualified Data.Set as Set
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.38a: a ballot was cast, and the players it was shown to -- every
-- player still in the game in an open vote, and in a secret one the voter and,
-- per CR 724.4, the player controlling the voter. Whether the vote is secret is
-- said apart, since those two may be every player there is.
data Voted = MkVoted
  { ballot :: Ballot.Ballot,
    audience :: Set.Set PlayerId.PlayerId,
    secret :: Bool
  }
  deriving (Eq, Ord, Show)
