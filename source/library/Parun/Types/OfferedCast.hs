{-# LANGUAGE Safe #-}

module Parun.Types.OfferedCast where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.ManaSpending as ManaSpending

-- | CR 608.2g: what a resolving effect's offer settles about one cast, of one half of one card.
data OfferedCast = MkOfferedCast
  { -- | Withhold announcements that would add mana to the cost, where the cast can do without.
    --
    -- The last asking of a forced cast, which its player could otherwise leave
    -- unmade
    -- (docs/decisions/whether-a-forced-cast-must-pay-an-optional-cost.md).
    bare :: Bool,
    -- | Whether the effect instructs the cast rather than allows it.
    obligation :: CastObligation.CastObligation,
    -- | The quality the offer states of the spell, re-asked at the mana value cast (CR 601.2e).
    admits :: CandidateCost.CandidateCost -> Integer -> Bool,
    -- | CR 118.9: the costs the cast may be announced for, replacing CR 601.2b's own unless empty.
    applied :: [CandidateCost.CandidateCost],
    -- | CR 118.14: how the caster may spend mana toward the cost.
    spending :: ManaSpending.ManaSpending,
    -- | CR 700.2: how many more modes than printed the caster may choose.
    additionalModes :: Natural.Natural
  }
