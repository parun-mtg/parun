{-# LANGUAGE Safe #-}

module Parun.Types.AlternativeKeywordCost where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.TurnScope as TurnScope

-- | The payload of Parun.Types.PlayerEffect's AlternativeKeywordCost arm.
-- CR 118.9 through CR 602.2b: the player may announce this cost in place of the
-- [cost] the keyword states, keeping the components its rule adds.
--
-- A keyword whose ability triggers states its cost in the CR 118.12 offer the
-- ability makes as it resolves, and this one is offered beside it there.
data AlternativeKeywordCost = MkAlternativeKeywordCost
  { -- | The rule 702 keyword whose cost it replaces (Parun.Types.ActivatedAbility.keyword).
    grantedBy :: KeywordDesignator.KeywordDesignator Keyword.Keyword,
    -- | The ability's source permanent, matched with the row's own permanent as Filter.IsSource.
    criterion :: Filter.Filter Keyword.Keyword,
    -- | Only the first matching activation of each turn the scope admits; Nothing is every one.
    --
    -- Unprinted: an ordinal on a triggered keyword's cost ("the first echo cost
    -- you pay each turn"), which is never offered. Parun.CardSpec's "no card
    -- writes an ordinal alternative to a triggered keyword's cost" keeps it out
    -- of card data.
    onlyFirst :: Maybe TurnScope.TurnScope,
    -- | What is paid instead of the keyword's stated cost.
    cost :: Cost.Cost Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
