{-# LANGUAGE Safe #-}

module Parun.Types.TurnTally where

import qualified Data.Set as Set
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- | What Parun.Types.Quantity's Tallied counts players doing this turn, or
-- during the turns a discard or draw tally names.
data TurnTally
  = -- | CR 701.9a: cards discarded, a cycled card included (CR 702.29a), of
    -- those the payload admits during the turns it names.
    CardsDiscarded DiscardTally.DiscardTally
  | -- | CR 121.1: cards drawn during the turn named -- Deem Inferior's "each card
    -- you've drawn this turn", Mine Is the Only Truth's "you drew a card last turn".
    CardsDrawn WhichTurn.WhichTurn
  | -- | CR 603.1b / 608.2i: how many of these acts (Parun.Types.PlayerAction)
    -- were done, each counted once.
    ActionsDone (Set.Set PlayerAction.PlayerAction)
  | -- | CR 700.17: spells and abilities modes were chosen for -- The Caretaker's
    -- "if you faced a dilemma this turn".
    DilemmasFaced
  | -- | CR 700.13: crimes committed -- Nimble Brigand's "if you've committed a
    -- crime this turn".
    CrimesCommitted
  | -- | CR 901.9: rolls of the planar die, a reroll counting
    -- (docs/decisions/which-face-of-a-rerolled-planar-die-a-trigger-reads.md) --
    -- Jace's Capenna's "each time the planar die was rolled this turn".
    PlanarDieRolls
  | -- | CR 305.2a: lands played, but not from these of the player's own zones
    -- (CR 400.3), a shared one whoever owns the land -- Spider-Man 2099's "from
    -- anywhere other than your hand". Empty is Fastbond's "if it wasn't the
    -- first land you played this turn".
    LandsPlayed (Set.Set Zone.Zone)
  | -- | CR 107.14 / 122.1: counters of this kind paid or otherwise lost --
    -- Izzet Generatorium's "you've paid or lost four or more {E} this turn".
    CountersLost PlayerCounterKind.PlayerCounterKind
  deriving (Eq, Ord, Show)
