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
-- are taken, what is done to them, and what the entering permanent gets for
-- each.
data ActOnPermanents = MkActOnPermanents
  { filter :: Filter.Filter Keyword.Keyword,
    -- | Nothing for a rewrite that places no counters.
    kind :: Maybe (CounterKind.CounterKind Keyword.Keyword),
    -- | CR 702.82a: counters of `kind` per sacrifice or counter removed; inert without a `kind`.
    --
    -- Evaluated against the ENTERING permanent after the choice is made, so it
    -- may name Parun.Engine.Binding.devouredThisWay
    -- (data/scenarios/replacement's "devour X puts the devoured count").
    each :: Quantity.Quantity,
    -- | What is done to each: a sacrifice only to the controller's own (CR 701.21a).
    act :: EntryAct.EntryAct,
    -- | Whether any number of them are taken, or every one.
    extent :: EntryExtent.EntryExtent,
    -- | CR 613.2a: the copiable power and toughness it enters with, evaluated once, after the act.
    size :: Maybe CharacteristicPT.CharacteristicPT
  }
  deriving (Eq, Ord, Show)
