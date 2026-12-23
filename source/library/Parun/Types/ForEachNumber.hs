{-# LANGUAGE Safe #-}

module Parun.Types.ForEachNumber where

import qualified Data.Sequence as Seq
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | A loop over NUMBERS rather than objects (CR 608.2c): the body run once for
-- each number from 1 up to the quantity, with that number bound under the
-- slot -- Ornate Imitations' "for each number between 1 and X, conjure a
-- random creature card with that mana value".
--
-- Parametric in the effect for Parun.Types.ForEach's reason.
data ForEachNumber effect = MkForEachNumber
  { -- | The last number, read once before the first iteration; 0 or less runs
    -- nothing.
    upTo :: Quantity.Quantity,
    -- | The name this iteration's number is bound under, for the body to read
    -- as a Quantity.InSlot.
    slot :: SlotName.SlotName,
    -- | The instructions run once per number, in written order (CR 608.2c).
    body :: Seq.Seq effect,
    -- | CR 118.12a's "unless [a player] pays", offered once PER NUMBER, the
    -- body running for a number only where the gate's branch selects someone --
    -- Delaying Shield's "for each delay counter removed this way, you lose 1
    -- life unless you pay {1}{W}". Offered as Parun.Types.ForEach's gate is,
    -- every offer before the first body runs. The players the branch selects for
    -- a number are bound for its body under Parun.Engine.Binding.gatePlayers,
    -- Rottenmouth Viper's "each opponent loses 4 life unless that player ...".
    -- Nothing is the ungated loop.
    -- Proved by the scenario
    -- delaying-shield-loses-1-life-per-delay-counter-left-unpaid.
    payGate :: Maybe PayGate.PayGate,
    -- | CR 608.2c: True where each number is an action of its own, "proliferate
    -- X times", so its events stand apart from the next number's, as
    -- Parun.Types.ForEach's `individually` has a member's. False makes the
    -- loop one event (Rottenmouth Viper's ruling of 2024-07-26).
    -- Proved by the scenario
    -- the-great-goblin-pings-for-each-of-expansion-algorithms-proliferations.
    individually :: Bool
  }
  deriving (Eq, Ord, Show)
