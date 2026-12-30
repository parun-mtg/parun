{-# LANGUAGE Safe #-}

module Parun.Types.CounterKindsFrom where

import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | CR 122.1: where an instruction reads the kinds of counter it acts on.
data CounterKindsFrom
  = -- | The kinds on the objects the ref names, read as the instruction is reached (CR 608.2h).
    KindsOn ObjectRef.ObjectRef
  | -- | The kinds a trigger event bound under the slot (CR 122.6, 603.2).
    KindsBound SlotName.SlotName
  | -- | CR 122.1b / 702.1c: each designated keyword a named object has, every variant its own.
    KeywordsOn (KeywordDesignator.KeywordDesignator Keyword.Keyword) ObjectRef.ObjectRef
  deriving (Eq, Ord, Show)
