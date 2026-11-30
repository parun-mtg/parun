{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CastFrom where

import qualified Data.Data as Data
import qualified Numeric.Natural as Natural
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Quantity's WasCastFrom arm: WHO cast the spell (CR
-- 601.2a) and WHICH zone it was cast out of (CR 400.1), or any at all.
--
-- TWO references and not three. The rule distinguishes three roles -- the
-- caster, the owner of the zone's copy and the owner of the card -- but CR 400.3
-- puts a card only in its OWNER's library, hand or graveyard, so for every
-- per-player zone the last two are one question, and CR 400.1's shared zones
-- have no per-player copy for either to name. The printed clauses constrain the
-- two halves independently and in opposite directions: Breathless Knight's "you
-- cast it from a graveyard" is @Relative You@ over @Relative AnyPlayer@'s graveyards,
-- Fblthp, the Lost's "was cast from your library" is @Relative AnyPlayer@ over your own.
data CastFrom = MkCastFrom
  { caster :: PlayerRef.PlayerRef,
    -- | Nothing is CR 603.4's bare "if you cast it": cast from anywhere, outside
    -- the game included (CR 400.11), which no Or over zones can enumerate.
    from :: Maybe InZone.InZone,
    -- | Codespell Cleric's "if it was the SECOND spell you cast this turn": the
    -- cast's place among every spell its caster cast this turn, itself included
    -- (CR 601.2i), whatever zone each came from. Nothing for every clause
    -- printing no ordinal.
    ordinal :: Maybe Natural.Natural
  }
  deriving (Data.Data, Eq, Ord, Show)
