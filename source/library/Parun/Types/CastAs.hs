{-# LANGUAGE Safe #-}

module Parun.Types.CastAs where

import qualified Parun.Types.Keyword as Keyword

-- | What the announcement of one Parun.Types.CandidateCost makes of the spell
-- (CR 601.2b), which is the board it is judged on (CR 702.103d, 719.3a).
data CastAs = MkCastAs
  { -- | CandidateCost.keyword: the keyword ability that offered the cost.
    keyword :: Maybe Keyword.Keyword,
    -- | CR 719.3: cast as a prototyped spell.
    prototyped :: Bool,
    -- | CandidateCost.permittedBy: the graveyard keyword it is cast using.
    permittedBy :: Maybe Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
