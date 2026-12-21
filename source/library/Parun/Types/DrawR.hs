{-# LANGUAGE Safe #-}

module Parun.Types.DrawR where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily

-- | The payload of Parun.Types.ReplacementEffect's DrawR arm: whose card draws are
-- intercepted (CR 121.6 / 614.11), which spell or ability's draws (CR 609.1),
-- and what happens instead.
--
-- Fields rather than a pattern record, Parun.Types.BecomesTargetedTrigger's
-- posture: CR 121.2 has broken every instruction into individual draws before a
-- replacement sees one, so a draw carries no amount, and its only other facts
-- are the drawer and the cause.
data DrawR effect = MkDrawR
  { whose :: ControllerRelation.ControllerRelation,
    -- | CR 504.1 / 614.1a: Chains of Mephistopheles' "except the first one they
    -- draw in each of their draw steps" -- the row does not apply to the
    -- drawer's own Parun.Types.DrawKind TurnBased draw.
    exceptFirstInDrawStep :: Bool,
    -- | CR 614.1a: Reed Richards, Smartest Man's "the first time you would draw
    -- a card each turn", spent by any draw of the drawer's this turn that
    -- `exceptFirstInDrawStep` does not except.
    firstEachTurn :: Bool,
    -- | CR 702.29a: Just narrows the draw to one an ability a keyword of this
    -- family represents causes (Unpredictable Cyclone's "a cycling ability");
    -- Nothing admits any draw, caused or not.
    sourceKeyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 113.7: Just narrows the draw to one caused by a spell or ability
    -- whose source the Filter admits, read off its last known information
    -- (Unpredictable Cyclone's "of another nonland card"); Nothing admits any.
    sourceFilter :: Maybe (Filter.Filter Keyword.Keyword),
    rewrite :: DrawRewrite.DrawRewrite effect
  }
  deriving (Eq, Ord, Show)
