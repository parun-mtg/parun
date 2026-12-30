{-# LANGUAGE Safe #-}

module Parun.Types.CardArrivedIn where

import qualified Data.Set as Set
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- | CR 713.8e's second half: which zone the cards arrived in. The payload of
-- Parun.Types.EventShape's arm of the same name.
data CardArrivedIn = MkCardArrivedIn
  { to :: Zone.Zone,
    -- | The origins an arrival is NOT counted from; empty is "from anywhere".
    excluding :: Set.Set Zone.Zone,
    -- | CR 608.2i: which turn's log the arrivals are read from.
    --
    -- Unprinted: an arrival tally since your last turn or this game;
    -- Parun.EffectLintSpec's "no card writes a tally window nothing prints"
    -- keeps it out of card data.
    turn :: WhichTurn.WhichTurn
  }
  deriving (Eq, Ord, Show)
