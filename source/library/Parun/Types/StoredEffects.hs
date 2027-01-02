{-# LANGUAGE Safe #-}

module Parun.Types.StoredEffects where

import qualified Data.Sequence as Seq
import qualified Parun.Types.ActiveAttackProhibition as ActiveAttackProhibition
import qualified Parun.Types.ActiveAttackRequirement as ActiveAttackRequirement
import qualified Parun.Types.ActiveBlockRequirement as ActiveBlockRequirement
import qualified Parun.Types.ActiveCopy as ActiveCopy
import qualified Parun.Types.ActiveCopyCast as ActiveCopyCast
import qualified Parun.Types.ActiveEvasion as ActiveEvasion
import qualified Parun.Types.ActiveLaterPayment as ActiveLaterPayment
import qualified Parun.Types.ActiveObjectProhibition as ActiveObjectProhibition
import qualified Parun.Types.ActivePlayerEffect as ActivePlayerEffect
import qualified Parun.Types.ActiveReplacement as ActiveReplacement
import qualified Parun.Types.ActiveRuleWaiver as ActiveRuleWaiver
import qualified Parun.Types.Card as Card
import qualified Parun.Types.ContinuousEffect as ContinuousEffect
import qualified Parun.Types.DelayedTrigger as DelayedTrigger
import qualified Parun.Types.IgnoredAbility as IgnoredAbility
import qualified Parun.Types.PendingEntryEffect as PendingEntryEffect
import qualified Parun.Types.PendingReplacementEffect as PendingReplacementEffect
import qualified Parun.Types.PendingSkipEffect as PendingSkipEffect
import qualified Parun.Types.Prevention as Prevention

-- | CR 611.2: the rows resolutions stored, a list for each kind, so a reader of
-- one kind never scans another. A static ability's effects are re-derived live
-- and are not here.
data StoredEffects = MkStoredEffects
  { -- | CR 611.2: continuous effects, each with an expiry.
    continuousEffects :: [ContinuousEffect.ContinuousEffect Card.Card],
    -- | CR 613.1a / 611.2: copy effects with a duration; one with none is stamped on the object.
    copyEffects :: [ActiveCopy.ActiveCopy],
    -- | CR 614.3 / 615.3: floating replacement effects, each with an expiry and a use count.
    replacements :: [ActiveReplacement.ActiveReplacement],
    -- | CR 611.1 / 613.11: player- and rules-modifying effects, each with an expiry.
    playerEffects :: [ActivePlayerEffect.ActivePlayerEffect],
    -- | CR 509.1c / 613.11: blocking requirements, each with an expiry.
    blockRequirements :: [ActiveBlockRequirement.ActiveBlockRequirement],
    -- | CR 508.1d / 613.11: attacking requirements, each with an expiry.
    attackRequirements :: [ActiveAttackRequirement.ActiveAttackRequirement],
    -- | CR 611.2a / 613.11: per-object prohibitions, each with an expiry.
    objectProhibitions :: [ActiveObjectProhibition.ActiveObjectProhibition],
    -- | CR 508.1c / 611.1: attacking restrictions, each with an expiry.
    attackProhibitions :: [ActiveAttackProhibition.ActiveAttackProhibition],
    -- | CR 509.1b / 611.2c: classes of attackers that can't be blocked, each with an expiry.
    evasions :: [ActiveEvasion.ActiveEvasion],
    -- | CR 611.2c / 613.11: rule permissions over classes of creatures, each with an expiry.
    ruleWaivers :: [ActiveRuleWaiver.ActiveRuleWaiver],
    -- | CR 116.2d: the ignores players have paid for, each with an expiry.
    ignoredAbilities :: [IgnoredAbility.IgnoredAbility],
    -- | CR 116.2c: what a resolution left a player to pay for later, each with an expiry.
    laterPayments :: [ActiveLaterPayment.ActiveLaterPayment],
    -- | CR 601.3 / 707.12: permissions to cast a copy of a named card, each spent by one cast.
    copyCasts :: [ActiveCopyCast.ActiveCopyCast],
    -- CR 603.7: the delayed triggered abilities waiting for their trigger
    -- events.
    delayedTriggers :: Seq.Seq DelayedTrigger.DelayedTrigger,
    -- | CR 615.5: preventions whose additional effect hasn't run; empty at every priority window.
    pendingPreventionRiders :: Seq.Seq Prevention.Prevention,
    -- | CR 614.1a: effects applied in an event's place, not yet run; none at a priority window.
    --
    -- Every road that can fill it must drain it
    -- (Parun.Engine.Resolve.Effect.runReplacementEffects).
    pendingReplacementEffects :: Seq.Seq PendingReplacementEffect.PendingReplacementEffect,
    -- | CR 614.10b: the actions a skip put first in the next step, phase or turn to occur.
    pendingSkipEffects :: Seq.Seq PendingSkipEffect.PendingSkipEffect,
    -- | CR 614.1c: as-enters rewrites whose effects or CR 508.4 entry into combat haven't run.
    --
    -- An EntryRun.AsEnters one drains as it applies (CR 616.1f) or after its
    -- batch member (CR 616.1g), an EntryRun.Alongside one before its entry's
    -- event closes, the rest once no event is open; empty at every priority
    -- window.
    pendingEntryEffects :: Seq.Seq PendingEntryEffect.PendingEntryEffect
  }
  deriving (Eq, Ord, Show)
