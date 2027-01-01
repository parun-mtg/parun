{-# LANGUAGE Safe #-}

module Parun.Types.PlayerInstruction where

-- | What a player is instructed to do some number of times, as
-- Parun.Types.ProposedEvent's WouldPerform proposes it and
-- Parun.Types.InstructionR's rows name it (CR 614.1a).
--
-- Not more arms of Parun.Types.PlayerAction: a draw, a mill or a coin flip is
-- recorded as an event of its own, so a PlayerActs trigger on one would decode
-- and never fire.
data PlayerInstruction
  = -- | CR 121.2a: draw this many cards, raised once per drawer before CR 121.2's individual draws.
    --
    -- The count is the number the instruction NAMES, never a library or a hand
    -- size. CR 121.1's turn-based draw and CR 103.5's opening hand raise none.
    DrawCards
  | -- | CR 701.17a: mill this many cards, once for the whole instruction, positive counts only.
    --
    -- CR 701.17b's "as many as possible" is read off the settled count when the
    -- cards are taken.
    MillCards
  | -- | CR 705.1: flip a coin.
    --
    -- The one instruction no WouldPerform carries: an InstructionR naming it
    -- watches ProposedEvent's WouldThrow of coins, which a d20 roll may also
    -- become (DieRollRewrite.FlipCoinInstead).
    FlipCoin
  | -- | CR 701.34a: proliferate this many times, raised once per instruction.
    Proliferate
  | -- | CR 701.22a: scry this many cards, raised for a positive count only (CR 701.22b).
    Scry
  | -- | CR 701.55a / 701.55c: face a villainous choice this often, raised once per facing seat.
    FaceVillainousChoice
  | -- | The Unstable FAQ: assemble this many Contraptions, raised once per instruction.
    Assemble
  | -- | CR 701.50a / 701.50d: connive N, raised once per conniver, positive N only (CR 701.50e).
    Connive
  | -- | CR 701.44a: explore, raised once per explorer, and again for each explore a row adds.
    Explore
  | -- | CR 701.32c: set this many schemes in motion, raised once per instruction.
    SetInMotion
  | -- | CR 701.48a: learn this many times, raised once per instruction.
    Learn
  | -- | CR 707.10: copy this SPELL this many times, raised once per copied spell and copier.
    CopySpell
  | -- | CR 701.71a: empower Jace N, raised once per instruction and player.
    EmpowerJace
  deriving (Bounded, Enum, Eq, Ord, Show)
