{-# LANGUAGE Safe #-}

module Parun.Types.CounterKindsFrom where

import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 122.1: where an instruction reads the kinds of counter it acts on.
data CounterKindsFrom
  = -- | The kinds on the objects the ref names, read as the instruction is
    -- reached (CR 608.2h): Exotic Pets' "among creatures you control".
    KindsOn ObjectRef.ObjectRef
  | -- | The kinds a trigger event bound under the slot (CR 122.6, 603.2):
    -- Aragorn, Company Leader's "those kinds of counters".
    KindsBound SlotName.SlotName
  | -- | CR 122.1b / 702.1c: the keyword counter of each keyword the designator
    -- names that an object the ref names has, every variant its own kind:
    -- Kathril, Aspect Warper's "if a creature card in your graveyard has flying".
    KeywordsOn (KeywordDesignator.KeywordDesignator Keyword.Keyword) ObjectRef.ObjectRef
  deriving (Eq, Ord, Show)
