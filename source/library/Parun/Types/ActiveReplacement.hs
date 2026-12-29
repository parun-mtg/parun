{-# LANGUAGE Safe #-}

module Parun.Types.ActiveReplacement where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Condition as Condition
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.Expiry as Expiry
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PreventionRider as PreventionRider
import qualified Parun.Types.Recipient as Recipient
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementOrigin as ReplacementOrigin
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SourceChoices as SourceChoices
import qualified Parun.Types.SpellExile as SpellExile
import qualified Parun.Types.Timestamp as Timestamp
import qualified Parun.Types.Uses as Uses

-- | CR 614.3 / 615.3: a floating, resolution-generated replacement effect, held in
-- StoredEffects.replacements. The event-pipeline analog of ContinuousEffect: the
-- projection re-derives a permanent's static replacement abilities live, while
-- these are stored because the object that made them may be long gone.
--
-- `expiry` decides when a sweep drops it (Parun.Engine.Expiry; CR 514.2). Both
-- of the durations that need a producer here have one, run end to end by
-- Parun.ExpirySpec: CR 611.2a's turn-relative expiry by Dovin, Hand of Control's
-- -1, and CR 611.2b's conditional one by Old Fat Spider Can't See Me's chapter
-- II, whose shield lasts for as long as that Saga is on the battlefield.
-- `uses` is CR 614.3's used-up count, and the
-- prevention shields are the rows that do not use it: a CR 615.7 shield's
-- remaining amount rides DamageRewrite.PreventNext instead, because 615.7 counts
-- damage where this field counts applications, and an unbounded one (CR 615.3)
-- has nothing to count at all.
--
-- CR 615.7's multi-source choice is asked over
-- Parun.Engine.Event.Deal.resolveDamageBatch's batch: each DamageEvent still runs
-- its own CR 616.1 loop, and what the shielded player (or the shielded
-- permanent's controller) decides is how many of the shield's remaining POINTS
-- go to each of the events it contests, which CR 616.1's APNAP clause has
-- already grouped by chooser (Parun.Engine.Replacement.orderBatch).
--
-- `timestamp` doubles as this instance's CR 614.5 identity:
-- Bookkeeping.nextTimestamp is monotone, so no two floating replacements share one.
-- That identity is also what CR 615.13's preventions are GROUPED by
-- (Parun.Engine.Replacement.groupPreventions), so a shield spent across two
-- simultaneous events fires a "when damage is prevented" ability once -- and it
-- rides the recorded event, which is how a trigger is keyed to the prevention
-- that fired it ("prevented this way"; see Parun.Types.DamagePrevented).
--
-- `origin` is CR 614.15's question, and this carrier is the only one that can be
-- asked it: a self-replacement is an effect of a resolving spell or ability,
-- which is exactly what a floating, resolution-generated row is. The projection's
-- side of `collect` needs no such field, because CR 614.15 scopes a
-- self-replacement effect to a resolving spell or ability, ruling static
-- replacement abilities out.
data ActiveReplacement = MkActiveReplacement
  { effect :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    source :: ObjectId.ObjectId,
    -- | CR 109.5's "you", BAKED as the row is installed rather than re-derived
    -- from `source`, the same posture Parun.Types.ContinuousEffect and
    -- Parun.Types.PlayerEffect take: the source of a floating replacement is a
    -- resolving spell, and CR 608.2n has put it in its owner's graveyard as a NEW
    -- object (CR 400.7) long before the row is consulted. Gather Specimens makes
    -- it observable -- both halves of its text are relative to a player its own
    -- source can no longer name.
    --
    -- The projection's side of Parun.Engine.Replacement.collect needs no such
    -- field: a permanent's static replacement ability has its source on the
    -- battlefield, so "you" is read live -- which is also the rules' answer, since
    -- a stolen Furnace of Rath's "you" follows the theft.
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    uses :: Uses.Uses,
    origin :: ReplacementOrigin.ReplacementOrigin,
    -- | CR 702.88a / 716.3d: which rule exiles a resolving spell by this row
    -- (Parun.Engine.Replacement.installSpellMoveRow); Nothing on every other row.
    spellExile :: Maybe SpellExile.SpellExile,
    -- | CR 614.1: the printed "if" the installing clause carried
    -- (Parun.Types.Replace's own field), asked as the event would happen rather
    -- than gating whether the row was installed:
    -- Parun.Engine.Replacement.collect drops a row whose clause is false, and
    -- the row stays to be asked again.
    --
    -- Asked against the board Parun.Types.PrintedReplacement.condition is
    -- (Parun.Engine.Projection.boardAsEntering, CR 614.12a), but CR 109.5's
    -- "you" is the baked `controller` above. Nothing on every row the engine
    -- bakes.
    condition :: Maybe Condition.Condition,
    -- | CR 615.5's additional effect for a FLOATING row: Nothing on every row
    -- but a shield installed by one of the three prevention opcodes whose rider is
    -- non-empty. Copied forward to Parun.Types.ReplacementCandidate and then to
    -- Parun.Types.Prevention, since the row may be spent and dropped in the very
    -- application that fires it.
    --
    -- A whole Parun.Types.PreventionRider rather than the bare program a card
    -- writes (DamageR.riders), because this carrier is the one that must
    -- snapshot: the spell that installed the row is gone, so its chosen targets
    -- and its CR 109.5 "you" cannot be re-derived. A permanent's static ability
    -- keeps both live and needs no such field.
    rider :: Maybe PreventionRider.PreventionRider,
    -- | The objects and players the INSTALLING resolution's slots named,
    -- captured as the row is installed because the resolution's bindings end
    -- with it (as Parun.Types.DelayedTrigger does, CR 603.7c). It is what lets
    -- a pattern's Filter.IsBound name one object (Dire Fleet Daredevil's "that
    -- spell") or a player (Words of War's "any target", CR 115.4).
    --
    -- EMPTY for a row installed outside a resolution, but for a cast
    -- permission's entry rider and a mana rider's, which name their spell
    -- (Parun.Engine.Cast.installPermissionEntry,
    -- Parun.Engine.ManaRider.granted).
    --
    -- NARROWED to what the row itself names (Parun.Engine.Resolve's
    -- replacementRowSlots), so that CR 609.7a can read this map as the objects
    -- the waiting effect refers to. An id a resolution baked into the pattern
    -- is not here; Parun.Engine.Resolve.Common.referentsOfReplacement reports
    -- those.
    --
    -- REWRITTEN by CR 400.7h: Parun.Engine.Cast.followIntoSpell moves the name
    -- onto the spell a card cast under this row's source's permission becomes,
    -- and Parun.Engine.Event.Carry.reenter an EntryR row's onto the permanent
    -- that spell becomes (CR 608.3a, Boreal Outrider).
    slots :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    -- | CR 608.2h: the source's CR 607.2d choices, baked as the row is
    -- installed, so a later choice by the same source does not rewrite this
    -- row's. Proved by data/scenarios/avacyn-guardian-angel-keeps-each-creature-shields-own-colour.json.
    choices :: SourceChoices.SourceChoices
  }
  deriving (Eq, Ord, Show)
