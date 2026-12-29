{-# LANGUAGE Safe #-}

module Parun.Types.Prevention where

import qualified Data.Map as Map
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.Recipient as Recipient

-- | CR 615.13: one prevention effect, applied, having prevented `amounts` of
-- damage across the recipients that damage was addressed to.
--
-- `by` is the applying instance's CR 614.5 identity, both the GROUPING key and
-- a payload: every event of one batch prevented by ONE instance is one
-- prevention, and "prevented this way" compares against it (Phyrexian
-- Vindicator; see Parun.Types.DamagePrevented).
--
-- `amounts` is what this instance stopped, PER SOURCE and, within a source, PER
-- RECIPIENT: Comeuppance stopping two attackers at once is one prevention whose
-- rider reads each one's share, and Selfless Squire reads one recipient's. Both
-- are read off the event as PROPOSED, since the CR 616.1 loop's own answer is
-- the SURVIVING event. An entry may be 0: CR 615.12's inert application is on
-- this map so that its rider still queues.
--
-- `offered` is the damage this instance was applied to, prevented or not, under
-- the same keys: CR 615.5's "prevent that damage and remove that many", which
-- CR 615.12 has happen in full (Polukranos, Unchained's ruling), where "for
-- each 1 damage prevented this way" reads `amounts`.
--
-- `rider` is CR 615.5's additional effect, carried off the applying row so it
-- outlives it: a CR 615.7 shield spent to 0 is dropped in the very application
-- that fires the rider. Opaque to Parun.Engine.Damage, which queues it for
-- Parun.Engine.Resolve to run.
data Prevention = MkPrevention
  { by :: CandidateId.CandidateId,
    amounts :: Map.Map ObjectId.ObjectId (Map.Map Recipient.Recipient Natural.Natural),
    offered :: Map.Map ObjectId.ObjectId (Map.Map Recipient.Recipient Natural.Natural),
    rider :: Maybe PreventionRider.PreventionRider
  }
  deriving (Eq, Ord, Show)
