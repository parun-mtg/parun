{-# LANGUAGE Safe #-}

module Parun.Types.RedirectDamage where

import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.RedirectDestination as RedirectDestination
import qualified Parun.Types.Uses as Uses

-- | CR 614.9's redirection: for a duration, damage of some kind headed for one
-- recipient is dealt to another instead.
data RedirectDamage = MkRedirectDamage
  { duration :: Duration.Duration,
    -- | The kind of damage redirected; Nothing is every kind.
    kind :: Maybe DamageKind.DamageKind,
    -- | CR 615.7: how much damage it moves before it is spent; Nothing is no limit.
    amount :: Maybe Quantity.Quantity,
    -- | The covered recipients by ref, or beside DealtBy the SOURCE; Nothing where described below.
    from :: Maybe ObjectRef.ObjectRef,
    -- | The covered recipients DESCRIBED, read live at each damage event (CR 611.2c).
    whatRecipient :: Maybe (Filter.Filter Keyword.Keyword),
    -- | The covered PLAYER, as CR 109.5's relation to the controller.
    whoRecipient :: Maybe PlayerRelation.PlayerRelation,
    -- | Where the damage goes (CR 614.9).
    to :: RedirectDestination.RedirectDestination ObjectRef.ObjectRef,
    -- | CR 609.7a / 609.7b: what the source to choose must be; `And []` any, Nothing no choice.
    chosenSource :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 614.3: Once is spent by the first damage it moves, every simultaneous hit of it.
    uses :: Uses.Uses,
    -- | CR 609.7b: the source described, rechecked at each event, nobody choosing; `And []` is any.
    whatSource :: Filter.Filter Keyword.Keyword,
    -- | CR 120.1: which side of the event `from` names; `chosenSource` is not read beside DealtBy.
    direction :: DamageDirection.DamageDirection,
    -- | Whether the effect's controller may decline, asked as each damage event is replaced.
    optional :: Bool
  }
  deriving (Eq, Ord, Show)
