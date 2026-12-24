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
    -- | CR 111.13: the origins an entry does not count from -- the stack, for
    -- "whenever you create a token".
    excluding :: Set.Set Zone.Zone,
    -- | CR 712.11a: only a permanent that "enters transformed"
    -- (Moved.enteredTransformed).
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
      transformed = False
    }

-- | "Whenever a [type] enters": a permanent the Filter admits, once per entry.
matching :: Filter.Filter Keyword.Keyword -> EntersTrigger
matching f = defaultValue {permanent = ActingPermanent.Matching f}
