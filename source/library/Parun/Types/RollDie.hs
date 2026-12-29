{-# LANGUAGE Safe #-}

module Parun.Types.RollDie where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollExtreme as RollExtreme
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's RollDie arm (CR 706.1).
--
-- `sides` is CR 706.1a's N, the range the ANSWER is filtered back against. CR
-- 706.2 adds the modifier afterwards and nothing bounds the sum.
--
-- `count` is how many of those dice one instruction throws, a Quantity for
-- Neverwinter Hydra's "roll X dice".
--
-- `modifier` is what the roll's OWN instruction adds to or subtracts from the
-- natural result (CR 706.2), applied to EACH die.
--
-- `slot` binds the result the roller USES (CR 706.4), which `reading` picks
-- where there is more than one. Never the natural result, which only CR
-- 706.2b's reroll step reads (Parun.Engine.Dice.rerollOffers).
--
-- `other` binds "the other result", the one the roller did not choose; or the
-- second die's result where `reading` takes each on its own; or the second
-- count where `reading` counts results. But for that count it is meaningful
-- only where the instruction rolled exactly TWO dice: Parun.CardSpec's lint
-- holds data\/cards\/ to it, and at any other count the slot is left unbound.
--
-- `keep` is how many of the highest rolls the instruction ITSELF leaves, CR
-- 706.6 ignoring the rest ("ignore the lower roll"). The rest of `count` seeds
-- Parun.Types.Throw's `ignored`, which a replacement over the roll may then
-- raise (Pixie Guide), so an ignored roll never reaches CR 706.2b's modifiers
-- or the log a "whenever you roll" trigger reads.
--
-- `reading` is how `slot` reads several results: the roller's choice of one,
-- their total (zero where no die was thrown), each of two on its own
-- (Celebr-8000), or how many are of one class and, at `other`, of a second
-- (Luck Bobblehead). `other` is never meaningful beside the total.
--
-- CR 706.3's results table is not a field: a striation is a Parun.Types.Clause
-- gated on this slot (CR 706.3b, Parun.DiceSpec).
--
-- `roller` is CR 706.1's player the instruction is aimed at. Several throw in
-- APNAP order (CR 101.4), and CR 706.2b's pick and CR 706.4's choice belong to
-- each. Where several roll, `slot` binds the highest result any of them used,
-- and `other` is held by Parun.CardSpec's lint to the one-roller instruction.
--
-- `extreme` binds the players whose used results were at one end of the
-- instruction's rollers', for a later clause to name: every player tied for the
-- highest (Chaos Dragon), or the one lowest, its ties rerolled (Ricochet).
--
-- `store` is CR 706.8a's "store those results on it": the slot naming the
-- permanent every kept result is stored on. A storing instruction USES no one
-- result, so CR 706.4's reading is never asked and `slot` binds nothing.
--
-- Construct with BRACE syntax everywhere: positional construction absorbs a new
-- field in argument order with nothing red (#2009, #2021).
data RollDie = MkRollDie
  { sides :: Natural.Natural,
    count :: Quantity.Quantity,
    keep :: Maybe Natural.Natural,
    modifier :: Maybe Quantity.Quantity,
    reading :: DiceReading.DiceReading,
    slot :: SlotName.SlotName,
    other :: Maybe SlotName.SlotName,
    roller :: PlayerRef.PlayerRef,
    extreme :: Maybe RollExtreme.RollExtreme,
    store :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)

-- | What an instruction rolling ONE die writes, and the value the codec elides.
defaultCount :: Quantity.Quantity
defaultCount = Quantity.Literal 1

-- | What an instruction that reads no total writes, and the value the codec
-- elides.
defaultReading :: DiceReading.DiceReading
defaultReading = DiceReading.ChooseOne

-- | What an instruction rolled by its controller writes (CR 109.5), and the
-- value the codec elides.
defaultRoller :: PlayerRef.PlayerRef
defaultRoller = PlayerRef.Relative PlayerRelation.You
