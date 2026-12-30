{-# LANGUAGE Safe #-}

module Parun.Types.ObjectDamage where

import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageExtent as DamageExtent
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef

-- | The payload of Parun.Types.Quantity's DamageDealtThisTurn arm.
data ObjectDamage = MkObjectDamage
  { -- | Which side of the damage the object is on (CR 120.1).
    direction :: DamageDirection.DamageDirection,
    -- | CR 120.1 / 608.2h: what the source was as it dealt the damage, Nothing for any.
    by :: Maybe (Filter.Filter Keyword.Keyword),
    -- | Just Noncombat for CR 120.2b's alone, Nothing for any damage.
    kind :: Maybe DamageKind.DamageKind,
    -- | CR 120.1: beside DealtBy alone, which players were dealt it; Nothing for anything.
    to :: Maybe PlayerRef.PlayerRef,
    -- | CR 120.1: all the damage admitted, or the most of it with one other side.
    extent :: DamageExtent.DamageExtent,
    -- | CR 120.10: only the excess of that damage.
    excess :: Bool
  }
  deriving (Eq, Ord, Show)
