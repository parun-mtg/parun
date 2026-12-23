{-# LANGUAGE Safe #-}

module Parun.Types.ActOnPermanents where

import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.EntryAct as EntryAct
import qualified Parun.Types.EntryExtent as EntryExtent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 614.1a / 614.1c's as-enters effect on permanents already there: which
-- may be, or are, taken, what is done to them, and how many counters of which
-- kind the entering permanent takes for each one sacrificed or counter removed.
data ActOnPermanents = MkActOnPermanents
  { filter :: Filter.Filter Keyword.Keyword,
    -- | Nothing for a rewrite that places no counters -- the act is the
    -- whole of what the card asks.
    kind :: Maybe (CounterKind.CounterKind Keyword.Keyword),
    -- | CR 702.82a's devour N: how many counters of `kind` each sacrificed
    -- permanent, or each counter removed (Sin, Unending Cataclysm), buys. 1
    -- where the card prints "that many" (Shimatsu the Bloodcloaked), and inert
    -- where `kind` is Nothing, nothing being placed (Wood Elemental).
    --
    -- A Quantity and not a Natural, evaluated against the ENTERING permanent
    -- after the choice is made, so it may name Parun.Engine.Binding.devouredThisWay
    -- and be the count itself -- Thromok the Insatiable's "devour X, where X is
    -- the number of creatures devoured this way", which Parun.ReplacementSpec's
    -- "CR 702.82b sixteen +1/+1 counters" proves. Parun.Engine.Event.Core multiplies by
    -- the count, so 0 places nothing.
    each :: Quantity.Quantity,
    -- | What is done to each. A sacrifice takes only the controller's own
    -- permanents (CR 701.21a); a removal takes any player's.
    act :: EntryAct.EntryAct,
    -- | AnyNumber for the "any number of" printings, EveryMatching for
    -- Sheltered Valley's "sacrifice each other permanent named ...".
    extent :: EntryExtent.EntryExtent,
    -- | CR 613.2a: the power and toughness the entering permanent becomes, part
    -- of its copiable values and evaluated once, after the act. It names what was
    -- sacrificed as Parun.Engine.Binding.sacrificedPermanent (Dracoplasm).
    size :: Maybe CharacteristicPT.CharacteristicPT
  }
  deriving (Eq, Ord, Show)
