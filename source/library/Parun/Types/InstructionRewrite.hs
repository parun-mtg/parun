{-# LANGUAGE Safe #-}

module Parun.Types.InstructionRewrite where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.PlayerInstruction as PlayerInstruction
import qualified Parun.Types.Scaling as Scaling

-- | CR 614.1a: how a replacement rewrites a player's instruction to do something
-- some number of times (Parun.Types.PlayerInstruction).
data InstructionRewrite
  = -- | The instruction is resized, and stays STANDING at the new count, so CR
    -- 616.2's next iteration re-collects against it and a second such row
    -- rescales what the first left. Krark's Thumb's "flip two coins", Tekuthal,
    -- Inquiry Dominus's "proliferate twice" and Bruvac the Grandiloquent's "twice
    -- that many" are Multiply 2, as is Topography Tracker's "it explores, then
    -- it explores again"; Kenessos, Priest of Thassa's "that many plus
    -- one" and The Valeyard's "an additional time" (CR 701.55c) are AddMore 1.
    Scaled Scaling.Scaling
  | -- | Eligeth, Crossroads Augur's "draw that many cards instead" (CR 614.6):
    -- the instruction does not happen, and an instruction to draw its count
    -- does, proposed as an event of its own (CR 121.2a).
    DrawInstead
  | -- | Pokey, the Scallywagg's "you may instead roll a d20. 1-10 is tails and
    -- 11-20 is heads" (CR 614.1a / 614.6): the flip does not happen, and a d20
    -- is rolled for each of its coins, read back as that coin's face. Counts as
    -- rolling a die.
    RollD20Instead
  | -- | Leader, Super-Genius's "instead you draw a card, then that creature
    -- connives" and Twists and Turns' "instead you scry 1, then that creature
    -- explores" (CR 614.1a): the replacement's controller performs this
    -- instruction once, then the instruction happens as it stood, CR 614.5
    -- keeping this row off it.
    PerformFirst PlayerInstruction.PlayerInstruction
  | -- | Plots That Span Centuries' "set three schemes in motion instead" (CR
    -- 614.1a): the instruction stands at this count, whatever it was.
    SetTo Natural.Natural
  | -- | Retriever Phoenix's "you may instead return this card to the
    -- battlefield" (CR 614.1a / 614.6): the instruction does not happen, and
    -- the row's own source moves from its zone to the battlefield.
    ReturnSourceInstead
  deriving (Eq, Ord, Show)
