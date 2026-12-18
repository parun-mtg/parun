{-# LANGUAGE Safe #-}

module Parun.Types.PayToEnter where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PayToEnterBy as PayToEnterBy

-- | CR 614.1a / 614.12 / Heart of Yavimaya, Mox Diamond: "if this would enter,
-- [give up count filter] instead. If you do, put it onto the battlefield. If you
-- don't, put it into its owner's graveyard."
data PayToEnter = MkPayToEnter
  { count :: Natural.Natural,
    filter :: Filter.Filter Keyword.Keyword,
    by :: PayToEnterBy.PayToEnterBy
  }
  deriving (Eq, Ord, Show)
