{-# LANGUAGE Safe #-}

module Parun.Types.CastRepetition where

import qualified Parun.Types.OnePer as OnePer
import qualified Parun.Types.TotalCap as TotalCap
import qualified Parun.Types.UpToCasts as UpToCasts

-- | How many of the cards a CR 608.2g offer names may be cast under it. @Once@
-- is a choice among the named cards and a single cast (CR 601.3); @AnyNumber@
-- repeats that choice over the cards still on offer until the caster declines,
-- and is an offer of "the exiled card" over a linked pile too (CR 607.3).
-- Whether the cast is a "may" or an "if able" is Parun.Types.CastObligation's.
data CastRepetition
  = Once
  | AnyNumber
  | -- | Rod of Absorption's "cast any number of spells ... with total mana value
    -- X or less": @AnyNumber@ while the spells cast so far leave room for the
    -- next one's weight (CR 202.3).
    WithinTotal TotalCap.TotalCap
  | -- | Talent of the Telepath's "up to two": @AnyNumber@ capped at that many
    -- casts, and Invoke Calamity's at a total as well (CR 608.2h).
    UpTo UpToCasts.UpToCasts
  | -- | @AnyNumber@ with each card cast answering for a value of its own (CR
    -- 608.2d) -- one card per player, in any order (CR 608.2g): Jetsam's "a
    -- spell from each opponent's graveyard".
    OnePer OnePer.OnePer
  deriving (Eq, Ord, Show)
