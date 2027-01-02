{-# LANGUAGE Safe #-}

module Parun.Types.HistoryRead where

import qualified Data.Set as Set
import qualified Parun.Types.InstructedAct as InstructedAct
import qualified Parun.Types.PairedAction as PairedAction
import qualified Parun.Types.PermanentAction as PermanentAction
import qualified Parun.Types.PlayerAction as PlayerAction

-- | CR 733.3: which part of the turn's history (TurnRegisters.events or
-- TurnRegisters.activationsThisTurn) a construct reads, as
-- Parun.Engine.Interchangeable.Mentions classifies the effect DSL. Loop-local,
-- so no codec.
data HistoryRead
  = -- | Abilities activated onto the stack, and abilities that triggered (CR 602.2, 603.2).
    AbilityUses
  | -- | Acts of these kinds taken (CR 603.2), Parun.Types.PlayerAction.
    Acts (Set.Set PlayerAction.PlayerAction)
  | -- | Activations begun this turn, TurnRegisters.activationsThisTurn (CR 602.2).
    Activations
  | -- | Attackers declared (CR 508.1).
    Attacks
  | -- | Creatures that blocked (CR 509.3a).
    Blockers
  | -- | Attackers that became blocked (CR 509.1h).
    Blocks
  | -- | Blocking creatures paired with the attackers they block (CR 509.3b, 509.3d).
    BlockPairs
  | -- | Spells cast (CR 601.2i).
    Casts
  | -- | Coins flipped (CR 705.1).
    CoinFlips
  | -- | Spells convoked (CR 702.51a).
    Convokes
  | -- | Counters put on or removed from objects and players (CR 122).
    CounterMoves
  | -- | Spells and abilities countered (CR 701.6a).
    Counterings
  | -- | Crimes committed (CR 700.13).
    Crimes
  | -- | Damage dealt (CR 120.1).
    Damage
  | -- | Permanents that died (CR 700.4).
    Deaths
  | -- | Cards discarded (CR 701.9a).
    Discards
  | -- | Creatures that enlisted another (CR 702.154c).
    Enlists
  | -- | Permanents that entered the battlefield (CR 603.6a).
    Entries
  | -- | Mana spent to cast spells (CR 700.14).
    Expenditures
  | -- | Lands played (CR 305.1).
    LandPlays
  | -- | Life gained (CR 119.3).
    LifeGains
  | -- | Life lost (CR 119.3).
    LifeLosses
  | -- | Loyalty abilities activated (CR 606.3).
    LoyaltyActivations
  | -- | Players who became the monarch (CR 726.1).
    MonarchChanges
  | -- | Cards milled (CR 701.17a).
    Mills
  | -- | Zone changes, and players leaving the game (CR 400.7, 800.4a).
    Moves
  | -- | Planar die rolls (CR 901.9).
    PlanarRolls
  | -- | Die rolls, and the Attractions a roll visited (CR 706.2, 701.52a).
    Rolls
  | -- | Planeswalks (CR 901.11).
    Planeswalks
  | -- | Permanents that regenerated (CR 701.19a).
    Regenerations
  | -- | Abilities that resolved (CR 608.2).
    Resolutions
  | -- | What spells and abilities had players do (CR 700.17, 700.3).
    Instructions (Set.Set InstructedAct.InstructedAct)
  | -- | Permanents sacrificed (CR 701.21a).
    Sacrifices
  | -- | Acts of this kind one permanent did to another (CR 702.110b, 702.122c).
    PairedActs PairedAction.PairedAction
  | -- | Acts of this kind a permanent performed (CR 603.2).
    PermanentActs PermanentAction.PermanentAction
  | -- | Steps and phases that began (CR 500.1).
    StepBegins
  | -- | Objects and players that became targets (CR 601.2c).
    Targetings
  | -- | Permanents that became tapped (CR 701.26a).
    Taps
  | -- | Permanents tapped for mana (CR 106.12a).
    TapsForMana
  | -- | Permanents tapped to pay a cost, and what for (CR 601.2h).
    TapsToPay
  | -- | Abilities that triggered (CR 603.2).
    Triggers
  deriving (Eq, Ord, Show)
