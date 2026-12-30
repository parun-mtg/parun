{-# LANGUAGE Safe #-}

module Parun.Types.ActiveRuleWaiver where

import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.RuleWaiver as RuleWaiver
import qualified Parun.Types.Timestamp as Timestamp

-- | CR 611.2a / 611.2c / 613.11: a stored, resolution-generated rule
-- permission. Runtime-only: card data writes Parun.Types.WaiveRule.
--
-- 'affected' and 'while' are re-read against the live board at each look.
-- `controller` is STORED, since a sorcery source has moved by then. Nothing
-- observes `timestamp`.
data ActiveRuleWaiver = MkActiveRuleWaiver
  { source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    affected :: Filter.Filter Keyword.Keyword,
    waives :: RuleWaiver.RuleWaiver,
    while :: Maybe Condition.Condition
  }
  deriving (Eq, Ord, Show)
