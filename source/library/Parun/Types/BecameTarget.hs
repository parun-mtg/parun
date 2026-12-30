{-# LANGUAGE Safe #-}

module Parun.Types.BecameTarget where

import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.StackObjectKind as StackObjectKind

-- | CR 601.2c: one object or player becoming a target of a spell or ability,
-- recorded once per targeted recipient. A copy's targets are recorded too,
-- though nobody announced them (CR 707.10c).
data BecameTarget = MkBecameTarget
  { -- | CR 115.1: what became a target, object or player, by its live id at the announcement.
    targeted :: Recipient.Recipient,
    -- | The STACK object that named it: for an ability, the ability and not CR 113.7's source.
    source :: ObjectId.ObjectId,
    -- | What kind of stack object `source` is, carried because its matcher takes no GameState.
    kind :: StackObjectKind.StackObjectKind,
    -- | CR 405.4: who controlled `source` as it went on the stack, which it may have left since.
    controller :: PlayerId.PlayerId,
    -- | CR 702.165a: the family of the keyword representing `source`, if any, as of the event.
    keyword :: Maybe KeywordFamily.KeywordFamily,
    -- | CR 115.7: the source of the effect that changed `source`'s targets to this one, or Nothing.
    changedBy :: Maybe ObjectId.ObjectId,
    -- | CR 601.2c: whether a player chose it, its effect not having fixed or randomly drawn it.
    chosen :: Bool
  }
  deriving (Eq, Ord, Show)
