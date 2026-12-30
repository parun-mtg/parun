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

-- | CR 614.3 / 615.3: a floating, resolution-generated replacement effect, held
-- in StoredEffects.replacements because the object that made it may be long
-- gone.
--
-- `expiry` decides when a sweep drops it (Parun.Engine.Expiry; CR 514.2), and
-- `uses` is CR 614.3's used-up count. Prevention shields do not use it: a CR
-- 615.7 shield's remaining amount rides DamageRewrite.PreventNext instead,
-- because CR 615.7 counts damage where this field counts applications, and an
-- unbounded one (CR 615.3) has nothing to count.
--
-- `timestamp` doubles as this instance's CR 614.5 identity,
-- Bookkeeping.nextTimestamp being monotone. CR 615.13's preventions are grouped
-- by it too (Parun.Engine.Replacement.groupPreventions).
--
-- `origin` is CR 614.15's question, which only this carrier can be asked: a
-- self-replacement is an effect of a resolving spell or ability.
data ActiveReplacement = MkActiveReplacement
  { effect :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    source :: ObjectId.ObjectId,
    -- | CR 109.5's "you", baked as the row is installed rather than re-derived
    -- from `source`: CR 608.2n has put the resolving spell in its owner's
    -- graveyard as a new object (CR 400.7) long before the row is consulted
    -- (Gather Specimens).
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
    -- | CR 615.5's additional effect for a floating row: Nothing on every row
    -- but a shield whose rider is non-empty. Copied forward to
    -- Parun.Types.ReplacementCandidate and then to Parun.Types.Prevention,
    -- since the row may be spent and dropped in the very application that fires
    -- it.
    --
    -- A Parun.Types.PreventionRider rather than the bare program a card writes
    -- (DamageR.riders): the spell that installed the row is gone, so its chosen
    -- targets and its CR 109.5 "you" cannot be re-derived.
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
    -- NARROWED to what the row itself names
    -- (Parun.Engine.Resolve.Slots.replacementRowSlots), so that CR 609.7a can
    -- read this map as the objects the waiting effect refers to. An id a
    -- resolution baked into the pattern is not here;
    -- Parun.Engine.Resolve.Common.referentsOfReplacement reports those.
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
