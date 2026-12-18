{-# LANGUAGE Safe #-}

module Parun.Types.ExileTopFromGraveyard where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.CostComponent's ExileTopFromGraveyard arm: the
-- topmost this many cards of the paying player's graveyard the Filter admits,
-- which CR 404.2's fixed order identifies without a prompt.
--
-- PARAMETRIC in the keyword for the Filter it carries, exactly as
-- Parun.Types.CostComponent is.
data ExileTopFromGraveyard keyword = MkExileTopFromGraveyard
  { -- | CR 118.3: unpayable from a graveyard holding fewer matching cards;
    -- Spinning Darkness's "the top three black cards".
    count :: Natural.Natural,
    whichCards :: Filter.Filter keyword
  }
  deriving (Eq, Ord, Show)
