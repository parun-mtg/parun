{-# LANGUAGE Safe #-}

module Parun.Types.TimesHappened where

import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.WhichTurn as WhichTurn

-- | CR 608.2i: how many times a happening befell the object a
-- Parun.Types.Quantity.TimesHappened is evaluated against, during the turns
-- named.
data TimesHappened = MkTimesHappened
  { happening :: Happening.Happening,
    turn :: WhichTurn.WhichTurn
  }
  deriving (Eq, Ord, Show)
