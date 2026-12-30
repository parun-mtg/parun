{-# LANGUAGE Safe #-}

module Parun.Types.CausedBy where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 603.2 / 609.1: a trigger condition narrowed to the events a spell or
-- ability's effect caused, whose controller relates thus to CR 109.5's "you".
--
-- Parametric in the condition it narrows, so Parun.Types.TriggerCondition can
-- hold one without a module cycle.
data CausedBy condition = MkCausedBy
  { controller :: PlayerRelation.PlayerRelation,
    -- | CR 603.2: True narrows to an event whose player ("that player") is that controller.
    toController :: Bool,
    -- | CR 702.72c: only an ability of the BEARER by a keyword of this family; Nothing is any.
    sourceKeyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 112.1 / 113.3: only a spell, or only an ability, of this kind; Nothing is any.
    sourceKind :: Maybe StackObjectKind.StackObjectKind,
    -- | CR 113.7: only a source the Filter admits, read as the event happened; Nothing is any.
    sourceFilter :: Maybe (Filter.Filter Keyword.Keyword),
    condition :: condition
  }
  deriving (Eq, Ord, Show)
