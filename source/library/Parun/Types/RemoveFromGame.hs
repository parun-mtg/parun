{-# LANGUAGE Safe #-}

module Parun.Types.RemoveFromGame where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef

-- | What Effect.RemoveFromGame removes, to no zone at all, and whether from
-- the rest of the match too (CR 100.6a).
data RemoveFromGame
  = -- | These objects, out of this game alone.
    Objects ObjectRef.ObjectRef
  | -- | Every card with a name chosen for the source (CR 201.4), in any zone or sideboard, out of the match.
    ChosenName
  | -- | CR 400.11a: this many cards of a player's sideboard, which the controller looks at and chooses from, out of the match.
    FromSideboard PlayerRef.PlayerRef Natural.Natural
  deriving (Eq, Ord, Show)
