{-# LANGUAGE Safe #-}

module Parun.Types.Exert where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's Exert arm, one CR 701.43d paragraph.
data Exert keyword = MkExert
  { -- | What the creature must match to be offered the exert.
    gate :: Maybe (Filter.Filter keyword),
    -- | The name the paragraph's "when you do" triggers watch for (CR 607.2h), if it prints any.
    linked :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)

-- | "You may exert this creature as it attacks", and nothing more.
plain :: Exert keyword
plain = MkExert {gate = Nothing, linked = Nothing}
