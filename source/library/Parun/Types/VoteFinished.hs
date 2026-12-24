{-# LANGUAGE Safe #-}

module Parun.Types.VoteFinished where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Ballot as Ballot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.38a: one whole vote, its last ballot cast.
data VoteFinished = MkVoteFinished
  { -- | The players who voted, one who voted for nothing ("up to one") too.
    voters :: Set.Set PlayerId.PlayerId,
    -- | Every ballot, in voting order.
    ballots :: Seq.Seq Ballot.Ballot,
    -- | Whether the ballots were secret until this moment, which reveals them.
    secret :: Bool
  }
  deriving (Eq, Ord, Show)
