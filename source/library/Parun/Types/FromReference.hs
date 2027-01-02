{-# LANGUAGE Safe #-}

module Parun.Types.FromReference where

import qualified Data.Text as Text
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Quantity as Quantity

-- | The cards of the Oracle card reference (CR 108.1) a conjure picks over:
-- every card the reference holds, narrowed by the filter, the set and the pool.
data FromReference = MkFromReference
  { -- | Which cards are candidates, matched against the PRINTED card (CR 400.11).
    filter :: Filter.Filter Keyword.Keyword,
    -- | The bound 'Parun.Types.Operand.EnclosingAmount' reads; Nothing where the filter names none.
    amount :: Maybe Quantity.Quantity,
    -- | The set code, as 'Parun.Types.PrintingTable' keys it, that one of the card's printings is in; Nothing for any.
    set :: Maybe Text.Text,
    -- | The format's pool, as 'Parun.Types.LegalityTable' names it, the card is legal or restricted in; Nothing for any.
    pool :: Maybe Text.Text
  }
  deriving (Eq, Ord, Show)
