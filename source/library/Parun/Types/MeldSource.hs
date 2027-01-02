{-# LANGUAGE Safe #-}

module Parun.Types.MeldSource where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.ComponentCard as ComponentCard
import qualified Parun.Types.MeldKind as MeldKind
import qualified Parun.Types.PrintingId as PrintingId

-- | CR 701.42a: what is behind a melded permanent, or one a card became the
-- back face of: the printing its combined back face or the double-faced card
-- they make was interned as (CR 713.5c), and the cards representing it (CR
-- 108.3), for the rules that look past that (CR 202.3c, CR 713.8, CR 701.27h).
data MeldSource = MkMeldSource
  { result :: PrintingId.PrintingId,
    components :: NonEmpty.NonEmpty ComponentCard.ComponentCard,
    kind :: MeldKind.MeldKind
  }
  deriving (Eq, Ord, Show)
