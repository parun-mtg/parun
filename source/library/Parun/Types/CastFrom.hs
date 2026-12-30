{-# LANGUAGE Safe #-}

module Parun.Types.CastFrom where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Quantity's WasCastFrom arm: WHO cast the spell
-- (CR 601.2a) and WHICH zone it was cast out of (CR 400.1), or any at all. The
-- zone's owner is the card's owner too (CR 400.3).
data CastFrom = MkCastFrom
  { caster :: PlayerRef.PlayerRef,
    -- | Nothing is cast from anywhere, outside the game included (CR 400.11).
    from :: Maybe InZone.InZone,
    -- | Its place among every spell its caster cast this turn, from any zone (CR 601.2i), if asked.
    ordinal :: Maybe Natural.Natural
  }
  deriving (Eq, Ord, Show)
