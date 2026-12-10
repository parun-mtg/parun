{-# LANGUAGE Safe #-}

module Parun.Types.AlternativeKeywordCost where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.TurnScope as TurnScope

-- | The payload of Parun.Types.PlayerEffect's AlternativeKeywordCost arm:
-- Kíli the Resourceful's "you may pay {0} rather than pay the equip cost of the
-- first equip ability you activate each turn", New Perspectives' "pay {0} rather
-- than pay cycling costs", Heart of Kiran's "remove a loyalty counter from a
-- planeswalker you control rather than pay Heart of Kiran's crew cost". CR
-- 118.9 through CR 602.2b: the player may announce this cost at CR 601.2b in
-- place of the [cost] the keyword states, keeping the components its rule adds
-- (CR 702.29a's discard), and CR 118.9d then applies increases and reductions
-- to it.
--
-- A keyword whose ability TRIGGERS states its cost in the CR 118.12 offer the
-- ability makes as it resolves: Thick-Skinned Goblin's "you may pay {0} rather
-- than pay the echo cost for permanents you control" (CR 702.30a), offered
-- beside that cost by Parun.Engine.Resolve.Common.gateOptionsFor.
data AlternativeKeywordCost = MkAlternativeKeywordCost
  { -- | The rule 702 keyword whose ability it replaces the cost of -- "the
    -- EQUIP cost", compared through Parun.Types.ActivatedAbility.keyword.
    grantedBy :: KeywordDesignator.KeywordDesignator Keyword.Keyword,
    -- | The ability's source permanent, matched with the row's own permanent as
    -- Filter.IsSource: Heart of Kiran's "HEART OF KIRAN'S crew cost". And []
    -- is any.
    criterion :: Filter.Filter Keyword.Keyword,
    -- | "Of the FIRST equip ability you activate each turn", read exactly as
    -- Parun.Types.CostModifier.onlyNth's first is. Nothing is every matching
    -- activation.
    --
    -- Unprinted: an ordinal on a triggered keyword's cost ("the first echo cost
    -- you pay each turn"), which is never offered. Parun.CardSpec's "no card
    -- writes an ordinal alternative to a triggered keyword's cost" keeps it out
    -- of card data.
    onlyFirst :: Maybe TurnScope.TurnScope,
    -- | What is paid instead of the keyword's stated cost: the {0}, the
    -- loyalty counter.
    cost :: Cost.Cost Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
