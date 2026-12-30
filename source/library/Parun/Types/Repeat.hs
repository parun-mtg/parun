{-# LANGUAGE Safe #-}

module Parun.Types.Repeat where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Again as Again
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.PayGate as PayGate
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.SlotName as SlotName

-- | A process run again after each run: CR 608.2d's "may repeat this process",
-- a player's choice, or CR 608.2c's counted "repeat this process X more times".
data Repeat effect = MkRepeat
  { -- | Who is asked after each run, or how many more runs there are.
    again :: Again.Again,
    -- | The process, run in written order (CR 608.2c) before each ask.
    body :: Seq.Seq effect,
    -- | CR 118.12: run only if `body` was started. Its presence makes `body` a cost.
    ifDone :: Seq.Seq effect,
    -- | CR 706.3c: what must hold to be asked again; absent always asks. Only with AskPlayer.
    gate :: Maybe Condition.Condition,
    -- | Who is asked instead when the gate fails; absent ends the loop unasked. Only beside a gate.
    otherChooser :: Maybe PlayerRef.PlayerRef,
    -- | What going again does before the next run; a slot only this binds survives the rescope.
    ifAgain :: Seq.Seq effect,
    -- | CR 118.12: a cost offered in place of the ask, paid to go again. Only with AskPlayer.
    payGate :: Maybe PayGate.PayGate,
    -- | CR 608.2c: body slots joined across every run; every other keeps only the last run's.
    across :: Set.Set SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
