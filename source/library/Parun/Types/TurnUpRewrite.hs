{-# LANGUAGE Safe #-}

module Parun.Types.TurnUpRewrite where

import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.Becoming as Becoming
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1e: how an "As [this permanent] is turned face up ..." replacement
-- modifies the turning-over.
data TurnUpRewrite ability effect
  = -- | CR 702.37b: put counters on it, as an effect would, so CR 614.16's replacements apply.
    WithCounters WithCounters.WithCounters
  | -- | CR 303.4k: "you may attach it to" what the Filter admits (Gift of Doom).
    --
    -- Parun.Engine.Attach.turnUpHosts adds the enchant ability's conjunct, so
    -- card data must not write Filter.CanHostSubject.
    MayAttachTo (Filter.Filter Keyword.Keyword)
  | -- | CR 707.4 / 708.11: it may become a copy; Parun.CardSpec holds the entry riders absent.
    AsCopy (AsCopy.AsCopy ability effect)
  | -- | CR 208.2b / 614.1e: the controller chooses one of these shapes as it is turned face up.
    ChoiceOf [EntryOption.EntryOption ability]
  | -- | CR 614.1e / 611.2a: it becomes this for the rest of the game (The Good Time Sleuth).
    Becomes Becoming.Becoming
  deriving (Eq, Ord, Show)
