{-# LANGUAGE Safe #-}

module Parun.Types.PhasedOut where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ReturnEnding as ReturnEnding
import qualified Parun.Types.TapState as TapState

-- | CR 702.26b's status, carrying the player who controlled the permanent WHEN
-- IT PHASED OUT (CR 702.26a), and which schedule it phases in on.
--
-- `Directly` is CR 702.26a's: that player's next untap step. `Indirectly` is
-- CR 702.26g's: along with its host, so the stored player is no schedule.
--
-- `Orphaned` is CR 702.26n's second sentence: the player has left the game. The
-- player is not re-keyed to the seat whose untap step it now awaits, since
-- Parun.Engine.Phasing.phasedOutUnder asks who controlled it.
--
-- `Until` is CR 610.4's: the phase-in waits for `ending`, off CR 702.26a's
-- schedule (CR 610.4a). No ending once that phase-in was held (CR 101.2), so
-- only another effect phases the permanent in. The status is the one it takes
-- as it phases in (Parun.Types.PhaseOut.phasesIn), Nothing leaving it as it
-- was.
--
-- An indirect row's host is not stored: phasing leaves Object.attachedTo intact
-- (CR 702.26i).
data PhasedOut
  = Directly PlayerId.PlayerId
  | Indirectly PlayerId.PlayerId
  | Orphaned PlayerId.PlayerId
  | Until PlayerId.PlayerId (Maybe ReturnEnding.ReturnEnding) (Maybe TapState.TapState)
  deriving (Eq, Ord, Show)
