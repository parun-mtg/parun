{-# LANGUAGE Safe #-}

module Parun.Types.CausedBy where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 603.2 / 609.1: a trigger condition narrowed to the events a spell or
-- ability's effect caused, whose controller relates thus to CR 109.5's "you" --
-- Sacred Ground's "a spell or ability an opponent controls causes a land to be
-- put into your graveyard from the battlefield".
--
-- PARAMETRIC in the condition it narrows, Parun.Types.PlayerActed's posture, so
-- Parun.Types.TriggerCondition can hold one without a module cycle.
data CausedBy condition = MkCausedBy
  { controller :: PlayerRelation.PlayerRelation,
    -- | CR 603.2: True narrows to an event whose player ("that player") is that
    -- controller -- Widespread Panic's "causes its controller to shuffle".
    toController :: Bool,
    -- | CR 702.72c: Just narrows further, to an ability of the BEARER that a
    -- keyword of this family represents -- Mistbind Clique's "championed with
    -- this creature". Nothing admits any spell or ability.
    sourceKeyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 112.1 / 113.3: Just narrows to a spell or an ability of this kind
    -- (Firesong and Sunspeaker's "spell"); Nothing admits any.
    sourceKind :: Maybe StackObjectKind.StackObjectKind,
    -- | CR 113.7: Just narrows to a spell or ability whose source the Filter
    -- admits, read as the event happened (Firesong and Sunspeaker's "white
    -- instant or sorcery"); Nothing admits any.
    sourceFilter :: Maybe (Filter.Filter Keyword.Keyword),
    condition :: condition
  }
  deriving (Eq, Ord, Show)
