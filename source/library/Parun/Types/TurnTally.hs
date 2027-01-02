{-# LANGUAGE Safe #-}

module Parun.Types.TurnTally where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.DiscardTally as DiscardTally
import qualified Parun.Types.PlayerAction as PlayerAction
import qualified Parun.Types.PlayerCounterKind as PlayerCounterKind
import qualified Parun.Types.WhichTurn as WhichTurn
import qualified Parun.Types.Zone as Zone

-- | What Parun.Types.Quantity's Tallied counts players doing this turn, or
-- during the turns a discard or draw tally names.
data TurnTally
  = -- | CR 701.9a: the cards admitted that were discarded, a cycled one included (CR 702.29a).
    CardsDiscarded DiscardTally.DiscardTally
  | -- | CR 121.1: cards drawn during the turn named.
    CardsDrawn WhichTurn.WhichTurn
  | -- | CR 603.1b / 608.2i: how many of these acts were done, each counted once.
    ActionsDone (Set.Set PlayerAction.PlayerAction)
  | -- | CR 700.17: spells and abilities modes were chosen for.
    DilemmasFaced
  | -- | CR 700.13: crimes committed.
    CrimesCommitted
  | -- | CR 901.9: rolls of the planar die, a reroll counting.
    --
    -- docs/decisions/which-face-of-a-rerolled-planar-die-a-trigger-reads.md.
    PlanarDieRolls
  | -- | CR 706.2: dice whose result compares thus with a number, or CR 706.7's all; an ignored roll is none.
    DiceRolled (Maybe (Comparison.Comparison, Natural.Natural))
  | -- | CR 701.52a: different Attractions visited, those since gone among them.
    AttractionsVisited
  | -- | CR 305.2a: lands played, but not from these of the player's own zones (CR 400.3).
    LandsPlayed (Set.Set Zone.Zone)
  | -- | CR 701.26a: times they tapped a permanent of none of these card types as it became tapped.
    PermanentsTapped (Set.Set CardType.CardType)
  | -- | CR 107.14 / 122.1: counters of this kind paid or otherwise lost.
    CountersLost PlayerCounterKind.PlayerCounterKind
  | -- | CR 119.3 / 119.9: times life was gained, each gaining event once, however much it gained.
    LifeGains
  deriving (Eq, Ord, Show)
