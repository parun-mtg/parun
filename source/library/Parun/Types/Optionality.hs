{-# LANGUAGE Safe #-}

module Parun.Types.Optionality where

import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 603.5: whether a clause's instructions are OPTIONAL, the printed "may".
-- The ability goes on the stack regardless, and the choice is made as it
-- resolves (CR 608.2d).
--
-- That timing is why this is not a ModeSelection.ChooseBetween 0 1, modes being
-- chosen as the spell is cast (CR 601.2b): a declined ability would leave the
-- stack with no legal mode instead of resolving and doing nothing.
--
-- Scoped to a CLAUSE (CR 608.2e), the span one printed "may" governs: a "may"
-- over two instructions is one question, and two adjacent printed "may"s are
-- two (Shed Weakness).
--
-- CR 608.2g's own may/must axis ("instructs or allows") is a DIFFERENT
-- question, asked after this one over the span of one cast:
-- Parun.Types.CastObligation.
data Optionality
  = Mandatory
  | -- | CR 603.5: WHO is asked -- Jungle Wayfinder's "EACH PLAYER may search
    -- their library" asks the whole table, in APNAP order (CR 608.2e). Relative
    -- You is what every printed "you may" means (CR 113.8, 405.4), and the
    -- codec writes it as a bare tag.
    --
    -- HERE rather than on Parun.Types.Clause because a mandatory clause has
    -- nobody to name.
    --
    -- The seats that ACCEPT are bound under Binding.mayPlayers, which is how
    -- the clause's own instructions say "they".
    --
    -- The MayPass is AllSeatsFirst, CR 608.2e's order, unless a ruling has each
    -- seat decide and act in turn (Círdan the Shipwright's of 2023-06-16,
    -- proved by Parun.VoteSpec's "CR 101.4b each seat with no votes decides and
    -- puts its card before the next seat is asked"), or has the first
    -- acceptance end the asking (Sin Prodder's of 2016-04-08, proved by the
    -- scenario sin-prodder-stops-asking-once-an-opponent-accepts).
    Optional PlayerRef.PlayerRef MayPass.MayPass
  deriving (Eq, Ord, Show)
