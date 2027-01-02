{-# LANGUAGE Safe #-}

module Parun.Types.KeywordDesignator where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.KeywordFamily as KeywordFamily

-- | CR 702: WHICH RULE-702 ABILITY a card's sentence names, when the sentence
-- is about the ability rather than about the object that has it (Fluctuator).
--
-- A family where the sentence drops the payload, the whole keyword where it
-- keeps one or the keyword has none: a nullary family, or a representative
-- keyword read as its family, would give one sentence two spellings.
data KeywordDesignator keyword
  = -- | CR 702.6a: a keyword rule 702 writes with a payload, named with the payload dropped.
    OfFamily KeywordFamily.KeywordFamily
  | -- | CR 702.177a / 702.33f: one keyword, payload and all.
    OfKeyword keyword
  | -- | CR 607.2i / 702.33e: the object's own instances of a family, no sticker kicker's; of any keyword for Nothing (thoughtweft).
    Printed (Maybe KeywordFamily.KeywordFamily)
  | -- | CR 702.56b / 702.157b: the nth of an object's identical instances, counting from 1.
    OfInstance keyword Natural.Natural
  deriving (Eq, Ord, Show)
