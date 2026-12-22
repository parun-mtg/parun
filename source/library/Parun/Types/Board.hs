{-# LANGUAGE Safe #-}

module Parun.Types.Board where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Numeric.Natural as Natural
import qualified Parun.Types.AttackOption as AttackOption
import qualified Parun.Types.Crown as Crown
import qualified Parun.Types.Label as Label
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.Seat as Seat
import qualified Parun.Types.StackPlacement as StackPlacement

-- | The observable state a scenario starts from, placed directly rather than
-- played in. Seat order is turn order.
data Board = MkBoard
  { seats :: NonEmpty.NonEmpty Seat.Seat,
    active :: Label.Label,
    -- | CR 405.2: the spells on the stack, top first.
    stack :: Seq.Seq StackPlacement.StackPlacement,
    -- | CR 500.1: which turn of the game it is.
    turn :: Natural.Natural,
    phase :: Phase.Phase,
    -- | CR 726.1: the seat holding each crown; a crown nobody holds has no key.
    crowns :: Map.Map Crown.Crown Label.Label,
    -- | CR 727.1: the seat that has the initiative.
    initiative :: Maybe Label.Label,
    -- | CR 806.2b: the attack option the game uses; Nothing is CR 507.1's
    -- choice among every opponent.
    attackOption :: Maybe AttackOption.AttackOption,
    -- | CR 903.12a: whether the game is Brawl.
    brawl :: Bool,
    -- | CR 805.1: whether each team takes its turns together.
    sharedTeamTurns :: Bool,
    -- | CR 810.4 / 904.13b: whether each team shares one life total.
    sharedTeamLife :: Bool,
    -- | CR 804.2: whether each creature can be deployed to a teammate.
    deployCreatures :: Bool,
    -- | CR 810: whether the game is Two-Headed Giant.
    twoHeadedGiant :: Bool,
    -- | CR 811: whether the game is Alternating Teams.
    alternatingTeams :: Bool,
    -- | CR 407.1: whether the scenario's game is played for ante.
    ante :: Bool
  }
  deriving (Eq, Ord, Show)
