{-# LANGUAGE Safe #-}

module Parun.Types.MeldSource where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 701.42a: what is behind a melded permanent: the printing its combined
-- back face was interned as, its only characteristics (CR 713.5c), and the
-- cards representing it (CR 108.3), for the rules that look past those
-- (CR 202.3c, CR 713.8, CR 701.27h).
data MeldSource = MkMeldSource
  { result :: PrintingId.PrintingId,
    components :: NonEmpty.NonEmpty ComponentCard.ComponentCard
  }
  deriving (Eq, Ord, Show)
