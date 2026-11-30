{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ForbiddenPayment where

import qualified Data.Data as Data
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | What Parun.Types.ForbiddenAct's PayToCastOrActivate says a player can't
-- pay toward a cast or an activation (CR 601.2h, 602.2b).
data ForbiddenPayment
  = -- | CR 119.4b / Karn's Sylex: paying life.
    PayingLife
  | -- | CR 701.21a / Yasharn, Implacable Earth: sacrificing a permanent the
    -- Filter admits.
    Sacrificing (Filter.Filter Keyword.Keyword)
  deriving (Data.Data, Eq, Ord, Show)
