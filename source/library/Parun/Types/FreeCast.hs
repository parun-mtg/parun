{-# LANGUAGE Safe #-}

module Parun.Types.FreeCast where

import qualified Parun.Types.CostComponent as CostComponent
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PermissionCost as PermissionCost
import qualified Parun.Types.PermissionLimit as PermissionLimit
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.TurnOrdinal as TurnOrdinal
import qualified Parun.Types.Zone as Zone

-- | The payload of Parun.Types.PlayerEffect's PayRatherThanManaCost arm: which
-- spells CR 118.9's grant covers, what their caster pays instead, and what
-- limits its use.
data FreeCast = MkFreeCast
  { -- | The spells covered, read off the card's CR 613.1 view where it is cast from.
    spells :: Filter.Filter Keyword.Keyword,
    -- | CR 118.9: what is paid in place of the mana cost; {0} where the grant pays no mana.
    price :: PermissionCost.PermissionCost,
    -- | CR 118.9: the non-mana components paid in its place, read against the SPELL being cast.
    instead :: [CostComponent.CostComponent Keyword.Keyword],
    -- | CR 109.5: the filter's EnclosingAmount, read for the grant's SOURCE, where it has one.
    amount :: Maybe Quantity.Quantity,
    -- | The grantee's own zone the cast must begin in; Nothing where the sentence names none.
    from :: Maybe Zone.Zone,
    -- | Which of a turn's casts matching `spells` it reaches; Nothing reaches every one.
    onlyNth :: Maybe TurnOrdinal.TurnOrdinal,
    -- | How often it may be used, spent only by a cast that pays this grant's cost.
    limit :: PermissionLimit.PermissionLimit,
    -- | CR 601.3c: whether a cast paying this grant's cost may be made as though with flash.
    asThoughFlash :: Bool
  }
  deriving (Eq, Ord, Show)
