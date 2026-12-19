{-# LANGUAGE Safe #-}

module Parun.Types.SacrificeAnyNumber where

import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SacrificeCause as SacrificeCause
import qualified Parun.Types.SacrificeExtent as SacrificeExtent

-- | CR 614.1a / 614.1c's as-enters sacrifice: which permanents may be, or are,
-- sacrificed, and how many counters of which kind the entering permanent takes per sacrifice.
data SacrificeAnyNumber = MkSacrificeAnyNumber
  { filter :: Filter.Filter Keyword.Keyword,
    -- | Nothing for a rewrite that places no counters -- the sacrifice is the
    -- whole of what the card asks.
    kind :: Maybe (CounterKind.CounterKind Keyword.Keyword),
    -- | CR 702.82a's devour N: how many counters of `kind` each sacrificed
    -- permanent buys. 1 where the card prints "that many" (Shimatsu the
    -- Bloodcloaked), and inert where `kind` is Nothing, nothing being placed
    -- (Wood Elemental).
    --
    -- A Quantity and not a Natural, evaluated against the ENTERING permanent
    -- after the choice is made, so it may name Parun.Engine.Binding.devouredThisWay
    -- and be the count itself -- Thromok the Insatiable's "devour X, where X is
    -- the number of creatures devoured this way", which Parun.ReplacementSpec's
    -- "CR 702.82b sixteen +1/+1 counters" proves. Parun.Engine.Event.Core multiplies by
    -- the count, so 0 places nothing.
    each :: Quantity.Quantity,
    -- | Devour for the row Parun.Engine.Keyword mints for CR 702.82a / 702.82c,
    -- whose sacrifices CR 702.82b calls devoured; Ordinary for a card's own
    -- as-enters sacrifice (Shimatsu the Bloodcloaked).
    --
    -- Unprinted: Devour written by a card, a devouring sacrifice without the
    -- keyword. Parun.EffectLintSpec's "no card writes a devour sacrifice" keeps
    -- it out of card data.
    cause :: SacrificeCause.SacrificeCause,
    -- | AnyNumber for the "sacrifice any number of" printings, EveryMatching for
    -- Sheltered Valley's "sacrifice each other permanent named ...".
    extent :: SacrificeExtent.SacrificeExtent
  }
  deriving (Eq, Ord, Show)
