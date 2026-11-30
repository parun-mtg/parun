{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.TimesHappened where

import qualified Data.Data as Data
import qualified Parun.Types.Happening as Happening
import qualified Parun.Types.WhichTurn as WhichTurn

-- | CR 608.2i: how many times a happening befell the object a
-- Parun.Types.Quantity.TimesHappened is evaluated against during the turns
-- named -- Moraug, Fury of Akoum's "for each time it has attacked this turn",
-- Porcuparrot's "the number of times this creature has mutated".
data TimesHappened = MkTimesHappened
  { happening :: Happening.Happening,
    turn :: WhichTurn.WhichTurn
  }
  deriving (Data.Data, Eq, Ord, Show)
