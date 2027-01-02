{-# LANGUAGE Safe #-}

module Parun.Types.EntersTrigger where

import qualified Data.Set as Set
import qualified Parun.Types.ActingPermanent as ActingPermanent
import qualified Parun.Types.Batching as Batching
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Zone as Zone

-- | CR 603.6a: a permanent entering the battlefield -- which one, and per
-- permanent or per batch (CR 603.2c).
data EntersTrigger = MkEntersTrigger
  { permanent :: ActingPermanent.ActingPermanent,
    batching :: Batching.Batching,
    -- | Origins that don't count, for "if it didn't enter from" one (Name-Sticker Goblin).
    excluding :: Set.Set Zone.Zone,
    -- | CR 701.7a, 111.13: the event is a token being created, not a permanent entering.
    created :: Bool,
    -- | CR 712.11a: only a permanent that "enters transformed".
    transformed :: Bool
  }
  deriving (Eq, Ord, Show)

-- | "When this enters": the source, once per entry. The codec's defaults.
defaultValue :: EntersTrigger
defaultValue =
  MkEntersTrigger
    { permanent = ActingPermanent.Self,
      batching = Batching.EachOccurrence,
      excluding = Set.empty,
      created = False,
      transformed = False
    }

-- | "Whenever a [type] enters": a permanent the Filter admits, once per entry.
matching :: Filter.Filter Keyword.Keyword -> EntersTrigger
matching f = defaultValue {permanent = ActingPermanent.Matching f}
