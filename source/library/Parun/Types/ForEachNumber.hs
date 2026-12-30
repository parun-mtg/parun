{-# LANGUAGE Safe #-}

module Parun.Types.ForEachNumber where

import qualified Data.Sequence as Seq
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SlotName as SlotName

-- | A loop over NUMBERS (CR 608.2c): the body run once for each number from 1
-- up to the quantity, with that number bound under the slot.
data ForEachNumber effect = MkForEachNumber
  { -- | The last number, read once before the first iteration; 0 or less runs nothing.
    upTo :: Quantity.Quantity,
    -- | The name this iteration's number is bound under, read as a Quantity.InSlot.
    slot :: SlotName.SlotName,
    -- | The instructions run once per number, in written order (CR 608.2c).
    body :: Seq.Seq effect,
    -- | CR 118.12a's "unless [a player] pays", offered once PER NUMBER; Nothing is ungated.
    --
    -- Every offer is made before the first body runs, and the players the gate
    -- selects are bound for that number's body under
    -- Parun.Engine.Binding.gatePlayers
    -- (delaying-shield-loses-1-life-per-delay-counter-left-unpaid).
    payGate :: Maybe PayGate.PayGate,
    -- | CR 608.2c: True where each number is an action of its own; False makes the loop one event.
    --
    -- (the-great-goblin-pings-for-each-of-expansion-algorithms-proliferations)
    individually :: Bool
  }
  deriving (Eq, Ord, Show)
