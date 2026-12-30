{-# LANGUAGE Safe #-}

module Parun.Types.OfferedCast where

import qualified Parun.Types.CandidateCost as CandidateCost
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.ManaSpending as ManaSpending

-- | CR 608.2g: what a resolving effect's offer settles about the one cast made
-- under it. Parun.Types.CastOffer is the offer as card data states it; this is
-- that offer worked out for one half of one card.
data OfferedCast = MkOfferedCast
  { -- | Withholds every announcement that would add mana to the cost, where the
    -- spell can be cast without it: the last asking of a cast an effect forces,
    -- whose player could otherwise leave it unmade by announcing a kicker and
    -- tapping nothing (Parun.Engine.Resolve.Effect.offerCastOnce). It also
    -- offers no modes and no answer about a keyword's optional cost that would
    -- leave the spell unable to be cast without a mana ability, where some
    -- other would not
    -- (docs/decisions/whether-a-forced-cast-must-pay-an-optional-cost.md).
    bare :: Bool,
    -- | Whether the effect instructs the cast rather than allows it
    -- (Scratch.mustCast).
    obligation :: CastObligation.CastObligation,
    -- | The quality the offer states of the spell, which CR 601.2e re-asks at
    -- the mana value cast.
    admits :: CandidateCost.CandidateCost -> Integer -> Bool,
    -- | CR 118.9: the costs the cast may be announced for, REPLACING CR
    -- 601.2b's own (CR 118.9a, 118.9b): a player casting a defeated Siege does
    -- not get to pay {2}{W} instead. Empty for CR 601.2b's own. A LIST because
    -- CR 118.9d keeps the face's additional costs, and one of those may print a
    -- CHOICE of payments (Cost.choiceVariants).
    applied :: [CandidateCost.CandidateCost],
    -- | CR 118.14: how the caster may spend mana toward the cost.
    spending :: ManaSpending.ManaSpending
  }
