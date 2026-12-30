{-# LANGUAGE Safe #-}

module Parun.Types.Optionality where

import qualified Parun.Types.MayPass as MayPass
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 603.5: whether a clause's instructions are optional, the printed "may",
-- asked as the ability resolves (CR 608.2d).
--
-- Not a ModeSelection.ChooseBetween 0 1: modes are chosen as the spell is cast
-- (CR 601.2b), so a declined ability would leave the stack instead of
-- resolving. CR 608.2g's "instructs or allows" is Parun.Types.CastObligation.
data Optionality
  = Mandatory
  | -- | CR 603.5: who is asked, in APNAP order (CR 608.2e), those who accept being "they".
    --
    -- The MayPass is AllSeatsFirst, CR 608.2e's order, unless a ruling says
    -- otherwise (Parun.VoteSpec's "each seat with no votes decides",
    -- data/scenarios/sin-prodder-stops-asking-once-an-opponent-accepts.json).
    Optional PlayerRef.PlayerRef MayPass.MayPass
  deriving (Eq, Ord, Show)
