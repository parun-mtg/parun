{-# LANGUAGE Safe #-}

module Parun.Types.ConjureDestination where

import qualified Parun.Types.ConjureEntry as ConjureEntry
import qualified Parun.Types.LibraryDepth as LibraryDepth

-- | Where an Alchemy conjure puts the card it creates. Digital-only, so there is no rule to cite.
data ConjureDestination
  = -- | "Into your hand".
    Hand
  | -- | At this depth; Nothing states no place, so 'Parun.Types.LibraryPosition.defaultValue'.
    Library (Maybe LibraryDepth.LibraryDepth)
  | -- | "Into your graveyard" (CR 404.1).
    Graveyard
  | -- | CR 403.1: onto the battlefield, with the status, combat state and host the sentence states.
    --
    -- The only arm that is an entry, so it needs CR 616.1's loop and the
    -- CR 603.6a trigger scan.
    Battlefield ConjureEntry.ConjureEntry
  | -- | "Into exile" (CR 406.1), face down for True (CR 406.3).
    Exile Bool
  | -- | CR 408.1: a plane or scheme face up in the command zone, in no deck, and not conjured.
    --
    -- No card represents it ('Parun.Types.Object.identity'), so it ceases to
    -- exist where a card would go to the bottom of a deck.
    Command
  deriving (Eq, Ord, Show)
