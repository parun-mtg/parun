{-# LANGUAGE Safe #-}

module Parun.Types.CardArrivedIn where

import qualified Data.Set as Set
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- | CR 713.8e's second half: which zone the cards arrived in. The origins
-- that do not count are the printed template's. The payload of
-- Parun.Types.EventShape's arm of the same name, which documents why the
-- destination is the load-bearing half.
data CardArrivedIn = MkCardArrivedIn
  { to :: Zone.Zone,
    -- | The origins an arrival is NOT counted from -- Dimir Strandcatcher's
    -- "from anywhere other than the battlefield". Empty is "from anywhere",
    -- which is what CR 713.8e's "changed zones" puts no condition on and what
    -- every other producer in the pool asks.
    --
    -- An EXCLUSION rather than the inclusive origin set Parun.Types.MovedBetween
    -- names, because that is the shape the printed template takes: an inclusive
    -- origin beside a destination is MovedBetween's own question asked of cards
    -- instead of objects. Welcome the Dead's "from your hand or library" is
    -- written here as every other origin excluded.
    excluding :: Set.Set Zone.Zone,
    -- | CR 608.2i: which turn's log the arrivals are read from -- this turn,
    -- or Ephara, God of the Polis's "last turn" (Game.turnLog).
    --
    -- Unprinted: an arrival tally since your last turn or this game;
    -- Parun.EffectLintSpec's "no card writes a tally window nothing prints"
    -- keeps it out of card data.
    turn :: WhichTurn.WhichTurn
  }
  deriving (Eq, Ord, Show)
