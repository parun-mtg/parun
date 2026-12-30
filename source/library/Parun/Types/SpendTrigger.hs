{-# LANGUAGE Safe #-}

module Parun.Types.SpendTrigger where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

-- | CR 603.7a: a delayed triggered ability created as its mana was produced,
-- one per mana (CR 106.6a), carried on the unit until it is spent.
--
-- Its text, source and controller are fixed then (CR 603.7e) and stamped here,
-- since the source may be gone by the spend.
data SpendTrigger = MkSpendTrigger
  { casts :: Filter.Filter Keyword.Keyword,
    activations :: Bool,
    spender :: PlayerRelation.PlayerRelation,
    ability :: TriggeredAbility.TriggeredAbility Card.Card (GrantedAbility.GrantedAbility Card.Card),
    source :: ObjectId.ObjectId,
    controller :: PlayerId.PlayerId,
    -- | CR 603.7b: the stated duration, whose end takes the ability and leaves the mana.
    expiry :: Maybe Expiry.Expiry
  }
  deriving (Eq, Ord, Show)
