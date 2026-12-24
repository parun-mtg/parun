{-# LANGUAGE Safe #-}

module Parun.Types.Exert where

import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.Keyword's Exert arm, one CR 701.43d paragraph.
-- PARAMETRIC in the keyword, for Parun.Types.Cycling's reason.
data Exert keyword = MkExert
  { -- | What the creature must match to be offered the exert (Combat Celebrant's
    -- "if this creature hasn't been exerted this turn").
    gate :: Maybe (Filter.Filter keyword),
    -- | The name the paragraph's "when you do" triggers watch for (CR 607.2h),
    -- Parun.Types.PermanentActed's `linked`; Nothing where it prints none.
    linked :: Maybe AbilityName.AbilityName
  }
  deriving (Eq, Ord, Show)

-- | "You may exert this creature as it attacks", and nothing more.
plain :: Exert keyword
plain = MkExert {gate = Nothing, linked = Nothing}
