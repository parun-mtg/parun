{-# LANGUAGE Safe #-}

module Parun.Types.Voted where

import qualified Data.Set as Set
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.38a: a ballot was cast, and the players it was shown to: in a secret
-- vote the voter, whoever an effect had choose it and, per CR 724.4, whoever
-- controls either. `secret` is said apart, since those may be every player
-- there is.
data Voted = MkVoted
  { ballot :: Ballot.Ballot,
    audience :: Set.Set PlayerId.PlayerId,
    secret :: Bool
  }
  deriving (Eq, Ord, Show)
