{-# LANGUAGE Safe #-}

module Parun.Types.RollDie where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.DiceReading as DiceReading
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RollExtreme as RollExtreme
import qualified Parun.Types.SlotName as SlotName

-- | The payload of Parun.Types.Effect's RollDie arm (CR 706.1). Construct with
-- BRACE syntax everywhere: positional construction absorbs a new field in
-- argument order with nothing red.
--
-- `sides` is CR 706.1a's N. CR 706.2 adds `modifier` afterwards, to EACH die,
-- and nothing bounds the sum.
--
-- `keep` is how many of the highest rolls the instruction ITSELF leaves,
-- CR 706.6 ignoring the rest.
--
-- `slot` binds the result the roller USES (CR 706.4), as `reading` has it,
-- never the natural result. Where several roll, in APNAP order (CR 101.4), it
-- binds the highest result any of them used.
--
-- `other` binds the result the roller did not choose, the second die's, or the
-- second count, as `reading` has it. But for that count it is meaningful only
-- for one roller's exactly TWO dice (Parun.CardSpec's "a roll binds the other
-- result"), being left unbound at any other count, and never beside the total.
--
-- `extreme` binds the players whose used results were at one end of the
-- instruction's rollers'.
--
-- `natural` binds the natural result of the one die kept (CR 706.2), as its last
-- reroll left it, unbound where a coin gave it or where several dice or rollers
-- did.
--
-- `store` is CR 706.8a's "store those results on it": the slot naming the
-- permanent every kept result is stored on. `slot` then binds nothing.
-- `emptying` has the results already stored there stop being stored first.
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
    store :: Maybe SlotName.SlotName,
    emptying :: Bool,
    natural :: Maybe SlotName.SlotName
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
