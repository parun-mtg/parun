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
-- attackers 'affected' describes can't be blocked by the creatures 'blockers'
-- describes. Outside the layer system (CR 613.11). Runtime-only: card data
-- writes Parun.Types.ForbidBeingBlocked.
--
-- 'affected' is re-read against the live board at each declaration.
-- `controller` is STORED, since a sorcery source has moved by then. `timestamp`
-- is unobserved.
data ActiveEvasion = MkActiveEvasion
  { source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    affected :: Filter.Filter Keyword.Keyword,
    -- | The blockers barred from each such attacker, matched in the attacker's context.
    blockers :: Filter.Filter Keyword.Keyword,
    -- | How many of 'blockers' may still block each such attacker; 0 is the outright restriction.
    allowed :: Natural.Natural
  }
  deriving (Eq, Ord, Show)
