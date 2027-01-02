{-# LANGUAGE Safe #-}

module Parun.Types.ReturnPermanents where

import qualified Parun.Types.CostAmount as CostAmount
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Zone as Zone

-- | The payload of Parun.Types.CostComponent's ReturnPermanents arm (CR 118.1):
-- return to its owner's hand or library (CR 400.3) exactly this many permanents
-- the payer chooses out of the ones the Filter admits.
--
-- Unprinted: another zone. Parun.Codec.ReturnPermanents refuses it.
data ReturnPermanents keyword = MkReturnPermanents
  { count :: CostAmount.CostAmount,
    whichPermanents :: Filter.Filter keyword,
    -- | A hand, or a library, which its owner then shuffles (CR 701.24a).
    into :: Zone.Zone
  }
  deriving (Eq, Ord, Show)
