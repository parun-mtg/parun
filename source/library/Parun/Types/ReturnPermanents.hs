{-# LANGUAGE Safe #-}

module Parun.Types.ReturnPermanents where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter

-- | The payload of Parun.Types.CostComponent's ReturnPermanents arm (CR 118.1):
-- return to its owner's hand (CR 400.3) exactly this many permanents the payer
-- chooses out of the ones the Filter admits.
data ReturnPermanents keyword = MkReturnPermanents
  { count :: CostAmount.CostAmount,
    whichPermanents :: Filter.Filter keyword
  }
  deriving (Eq, Ord, Show)
