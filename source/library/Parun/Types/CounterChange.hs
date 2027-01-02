{-# LANGUAGE Safe #-}

module Parun.Types.CounterChange where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.CounterKind as CounterKind
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ObjectSnapshot as ObjectSnapshot
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 122: counters of one kind left an object. `snapshot` is the object as they left (CR 608.2i).

-- Both counts, because CR 310.12b's Siege ability asks whether the LAST counter
-- left, which the amount alone can't answer.
data CounterChange = MkCounterChange
  { object :: ObjectId.ObjectId,
    kind :: CounterKind.CounterKind Keyword.Keyword,
    before :: Natural.Natural,
    after :: Natural.Natural,
    snapshot :: ObjectSnapshot.ObjectSnapshot,
    -- | Who removed them; Nothing for damage (CR 120.3c, 120.3h) and SBAs (CR 704.5q, 704.5r).
    remover :: Maybe PlayerId.PlayerId,
    -- | CR 120.3c / 120.3h: who controlled the sources whose damage removed them.
    damagers :: Set.Set PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
