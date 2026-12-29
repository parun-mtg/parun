{-# LANGUAGE Safe #-}

module Parun.Types.TurnUpRewrite where

import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1e: how an "As [this permanent] is turned face up ..." replacement
-- modifies the turning-over. A separate type from EntryRewrite, because CR
-- 614.1d's rewrites include ones turning over cannot do (CR 616.1b, 110.5b);
-- the arms both can do share EntryRewrite's payloads.
data TurnUpRewrite ability effect
  = -- | CR 702.37b: "put a +1/+1 counter on it". The kind and the count ride the
    -- constructor, as EntryRewrite.WithCounters' do, and the counters are placed
    -- through Parun.Engine.Event.Core.putCounters -- CR 122.6's funnel -- so CR 614.16
    -- applies and Doubling Season doubles a megamorph's counter.
    WithCounters WithCounters.WithCounters
  | -- | CR 303.4k: "you may attach it to a creature" (Gift of Doom).
    --
    -- The Filter is the card's own destination TEXT and nothing more.
    -- Parun.Engine.Attach.turnUpHosts adds CR 303.4k's enchant-ability
    -- conjunct, so Filter.CanHostSubject must not be written into the card
    -- data.
    MayAttachTo (Filter.Filter Keyword.Keyword)
  | -- | CR 707.4 / 708.11: "as this creature is turned face up, you may choose
    -- another creature ... it becomes a copy of that creature" (Vesuvan
    -- Shapeshifter). EntryRewrite.AsCopy's payload, read the same way except
    -- that nothing enters: CR 614.1d's `tapped` and CR 707.9e's `counters`
    -- are entry riders, which Parun.CardSpec holds no turn-up row states.
    AsCopy (AsCopy.AsCopy ability effect)
  | -- | CR 208.2b / 614.1e / Aquamorph Entity: the controller chooses one of these
    -- shapes as it is turned face up.
    ChoiceOf [EntryOption.EntryOption]
  deriving (Eq, Ord, Show)
