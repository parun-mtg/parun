{-# LANGUAGE Safe #-}

module Parun.Types.ExtraTurn where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 500.7: one turn that has been created and not yet taken, as an entry on
-- GameState.extraTurns, or on GameState.awaitingExtraTurns until the turn it
-- follows begins.
--
-- `skipped` is CR 500.11's, scoped to this turn: phrased as "your next untap
-- step" (CR 614.10a), one would land on the wrong turn as soon as a second
-- extra-turn effect resolved after this one.
--
-- `source` is CR 113.7's source of the effect that created the turn, which the
-- skips' ActiveReplacements name.
--
-- `createdAt` is the turn's identity: "your next turn" is a different turn once
-- a later effect creates another.
data ExtraTurn = MkExtraTurn
  { taker :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    skipped :: Set.Set PhaseSelector.PhaseSelector,
    createdAt :: Timestamp.Timestamp
  }
  deriving (Eq, Ord, Show)
