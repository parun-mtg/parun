{-# LANGUAGE Safe #-}

module Parun.Types.ActiveEvasion where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 509.1b / 611.2c: a stored, resolution-generated restriction that the
-- attackers 'affected' describes can't be blocked by the creatures
-- 'blockers' describes, held in StoredEffects.evasions (Veiling Oddity).
--
-- Read at Parun.Engine.CombatRestriction.storedEvasions, 'affected' re-read
-- against the live board at each declaration. OUTSIDE the layer system (CR
-- 613.11), and `controller` is STORED, both for ActiveAttackProhibition's
-- reasons. `timestamp` is unobserved.
--
-- Runtime-only: card data writes Parun.Types.ForbidBeingBlocked, never one of
-- these.
data ActiveEvasion = MkActiveEvasion
  { source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    affected :: Filter.Filter Keyword.Keyword,
    -- | The blockers barred from each such attacker, matched in the attacker's
    -- context (Parun.Types.ForbidBeingBlocked's 'blockers').
    blockers :: Filter.Filter Keyword.Keyword,
    -- | Parun.Types.ForbidBeingBlocked's 'allowed'. A row allowing some is read
    -- at Parun.Engine.CombatRestriction.blockedLimits instead.
    allowed :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
