{-# LANGUAGE Safe #-}

module Parun.Types.SearchDestination where

import qualified Numeric.Natural as Natural

-- | CR 701.23: where a search puts what it finds. One arm per printed sentence,
-- since a Parun.Types.Zone cannot say "tapped".
data SearchDestination
  = -- | CR 110.5b: onto the battlefield untapped, no rider but Parun.Types.Search.counters.
    Battlefield
  | -- | Evolving Wilds' "put it onto the battlefield tapped".
    BattlefieldTapped
  | -- | CR 701.23e: revealed, then put into hand; a find kept private is Hand.
    RevealThenHand
  | -- | Exiled with no reveal (CR 701.23e), public only for being in exile (CR 400.2).
    Exile
  | -- | Attached to the subject if it is still there, else revealed into hand (CR 608.2h).
    --
    -- Enters ALREADY attached, so CR 303.4f never asks for a host. A card the
    -- host can't legally hold stays in the library (CR 303.4i;
    -- data/scenarios/aura's Auratouched Mage scenarios).
    BattlefieldAttachedOrHand
  | -- | Attached to the subject; else an Aura stays put (CR 303.4i), an Equipment enters bare.
    BattlefieldAttached
  | -- | Grim Reminder's "reveal it", the card staying where it was found (CR 701.20b).
    Reveal
  | -- | Left where it was found, unrevealed (CR 701.23e).
    Stay
  | -- | Revealed, left out of the shuffle (CR 701.24b), then put on top.
    RevealThenTop
  | -- | CR 401.7: unrevealed, beneath this many cards after the shuffle, or on the bottom.
    Top Natural.Natural
  | -- | Rhystic Tutor's "put that card into your hand", unrevealed (CR 701.23e).
    Hand
  deriving (Eq, Ord, Show)
