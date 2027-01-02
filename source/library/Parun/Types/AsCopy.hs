{-# LANGUAGE Safe #-}

module Parun.Types.AsCopy where

import qualified Data.Sequence as Seq
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | CR 707.5 / 614.1c: the payload of the @AsCopy@ arm of
-- Parun.Types.EntryRewrite, of Parun.Types.TurnUpRewrite (CR 614.1e) and of
-- Parun.Types.AttachRewrite.
--
-- `eligible` is the printed noun phrase after "a copy of". It is NOT the
-- rewrite's @matching@ field, which says which ENTERING permanent the
-- replacement modifies (CR 614.12). Both are read with the replacement's source
-- as "this".
data AsCopy ability effect = MkAsCopy
  { eligible :: Filter.Filter Keyword.Keyword,
    -- | How many different objects it copies at once, or as many as there are; 1 for a plain copy.
    --
    -- Several are one set of values, Parun.Engine.Projection.View.withTotal's.
    -- Unprinted: counters or a linked trigger beside a count, which would read
    -- the first object alone, and which Parun.EffectLintSpec's "no copy of
    -- several objects reads which one it copied" keeps out of card data.
    count :: Quantity.Quantity,
    -- | CR 202.3 / 601.2h: `eligible`'s EnclosingAmount, read for the source as the offer is made.
    amount :: Maybe Quantity.Quantity,
    -- | CR 707.9: the "except ..." clause's parts, each unconditional or under CR 707.9f.
    clauses :: [CopyClause.CopyClause ability],
    -- | CR 614.1d: it enters TAPPED as the copy.
    --
    -- Not a second EntryRewrite.EntersTapState, which would tap a permanent
    -- that DECLINED the copy, nor a CopyException, status not being copiable
    -- (CR 707.2).
    tapped :: Bool,
    -- | CR 707.9g / 603.11: the linked "When you do, ...", armed only where a copy was made.
    --
    -- Here because the copy overwrites the permanent's own abilities
    -- (CR 707.2). It reads the copied object under
    -- Parun.Engine.Binding.copiedObject.
    whenYouDo :: Seq.Seq effect,
    -- | CR 707.5: where the candidates come from.
    among :: CopyDomain.CopyDomain,
    -- | CR 611.2a: how long the copy lasts, stored as a Parun.Types.ActiveCopy; Nothing stamps it.
    duration :: Maybe Duration.Duration,
    -- | Which object becomes the copy: the entering one, or what it is attached to.
    --
    -- Onto its host and with no `duration`, the copy is a static ability's
    -- (CR 611.3a), stored to follow the host for as long as the source exists.
    recipient :: CopyRecipient.CopyRecipient,
    -- | The printed "you may"; False for a printed "choose" or a mandatory copy.
    optional :: Bool
  }
  deriving (Eq, Ord, Show)
