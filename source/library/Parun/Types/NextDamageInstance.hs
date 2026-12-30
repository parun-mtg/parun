{-# LANGUAGE Safe #-}

module Parun.Types.NextDamageInstance where

import qualified Data.Sequence as Seq
import qualified Parun.Types.DamageDirection as DamageDirection
import qualified Parun.Types.DamageKind as DamageKind
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.NextDamageOutcome as NextDamageOutcome
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRelation as PlayerRelation

-- | CR 615.8: the next instance of damage a source would deal, whatever its
-- size: over whom, from which source, for how long, and what happens to it. The
-- shield is then used up.
data NextDamageInstance effect = MkNextDamageInstance
  { duration :: Duration.Duration,
    -- | Combat or noncombat damage, as printed; Nothing takes both alike.
    kind :: Maybe DamageKind.DamageKind,
    -- | Per @direction@, the recipients (CR 615.8: a shield each) or the source, if named.
    ref :: Maybe ObjectRef.ObjectRef,
    -- | CR 611.2c: the objects one shield covers, read live; beside DealtBy, the recipients.
    whatRecipient :: Maybe (Filter.Filter Keyword.Keyword),
    -- | The players likewise, disjoined with the field above on the one shield.
    whoRecipient :: Maybe PlayerRelation.PlayerRelation,
    -- | Which side of the damage event @ref@ names.
    direction :: DamageDirection.DamageDirection,
    -- | CR 609.7a: what the source chosen must be, `And []` still a choice; Nothing asks no one.
    --
    -- Also written into Parun.Types.DamagePattern.whatSource, so that
    -- CR 609.7b's recheck happens at the damage event (CR 615.9). Not read
    -- beside DealtBy.
    chosenSource :: Maybe (Filter.Filter Keyword.Keyword),
    -- | CR 609.7b: the properties of a source nobody chooses, for both directions; `And []` is any.
    whatSource :: Filter.Filter Keyword.Keyword,
    -- | CR 615.5's additional effects, empty for none.
    riders :: Seq.Seq effect,
    -- | What happens to the instance.
    outcome :: NextDamageOutcome.NextDamageOutcome
  }
  deriving (Eq, Ord, Show)
