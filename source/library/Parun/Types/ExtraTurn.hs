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
-- `skipped` is CR 500.11's, scoped to THIS turn (Savor the Moment). The skips
-- travel WITH the turn: phrased as "your next untap step" (CR 614.10a, what
-- Effect.SkipPhase installs), one would land on the wrong turn as soon as a
-- second extra-turn effect resolved after this one.
--
-- `source` is CR 113.7's source of the effect that created the turn, carried so
-- the skips can become ActiveReplacements naming it when the turn begins
-- (Parun.Engine.Replacement.installTurnSkips).
--
-- `createdAt` is the turn's identity, so a delayed ability armed for "that
-- turn" (Onset.FromThatExtraTurn) and an effect lasting during it
-- (Duration.DuringThatExtraTurn) can name it: "your next turn" is a different
-- turn once a later effect creates another.
data ExtraTurn = MkExtraTurn
  { taker :: PlayerId.PlayerId,
    source :: ObjectId.ObjectId,
    skipped :: Set.Set PhaseSelector.PhaseSelector,
    createdAt :: Timestamp.Timestamp
  }
  deriving (Eq, Ord, Show)
