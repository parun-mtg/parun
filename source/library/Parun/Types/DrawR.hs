{-# LANGUAGE Safe #-}

module Parun.Types.DrawR where

import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DrawRewrite as DrawRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordFamily as KeywordFamily

-- | The payload of Parun.Types.ReplacementEffect's DrawR arm: whose card draws
-- are intercepted (CR 121.6 / 614.11), which spell or ability's (CR 609.1), and
-- what happens instead. No amount: a replacement sees individual draws
-- (CR 121.2).
data DrawR effect = MkDrawR
  { whose :: ControllerRelation.ControllerRelation,
    -- | CR 504.1 / 614.1a: skips the drawer's own Parun.Types.DrawKind TurnBased draw.
    exceptFirstInDrawStep :: Bool,
    -- | CR 614.1a: only the first draw each turn, one `exceptFirstInDrawStep` excepts not counting.
    firstEachTurn :: Bool,
    -- | CR 121.1: skips a draw by a player who has drawn no card this turn.
    exceptFirstEachTurn :: Bool,
    -- | CR 702.29a: the keyword family whose ability must cause the draw; Nothing admits any.
    sourceKeyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 113.7: what the causing object's source must match, as last known; Nothing admits any.
    sourceFilter :: Maybe (Filter.Filter Keyword.Keyword),
    rewrite :: DrawRewrite.DrawRewrite effect
  }
  deriving (Eq, Ord, Show)
