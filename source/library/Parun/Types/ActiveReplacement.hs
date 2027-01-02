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

-- | CR 614.3 / 615.3: a floating, resolution-generated replacement effect,
-- stored because the object that made it may be long gone.
--
-- `uses` is CR 614.3's used-up count. A CR 615.7 shield's remaining amount
-- rides DamageRewrite.PreventNext instead: it counts damage, where this field
-- counts applications.
--
-- `timestamp` doubles as this instance's CR 614.5 identity,
-- Bookkeeping.nextTimestamp being monotone, and groups CR 615.13's preventions.
--
-- `origin` says whether this is CR 614.15's self-replacement.
data ActiveReplacement = MkActiveReplacement
  { effect :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    source :: ObjectId.ObjectId,
    -- | CR 109.5's "you", baked as the row is installed: its spell is gone by then (CR 400.7).
    controller :: PlayerId.PlayerId,
    timestamp :: Timestamp.Timestamp,
    expiry :: Expiry.Expiry,
    uses :: Uses.Uses,
    origin :: ReplacementOrigin.ReplacementOrigin,
    -- | CR 702.88a / 716.3d / 702.133a: which rule exiles a spell by this row, if one does.
    spellExile :: Maybe SpellExile.SpellExile,
    -- | CR 614.1: the installing clause's printed "if", asked as the event would happen.
    --
    -- A row whose clause is false stays to be asked again. The board is
    -- Parun.Engine.Projection.boardAsEntering's (CR 614.12a), but CR 109.5's
    -- "you" is the baked `controller`.
    condition :: Maybe Condition.Condition,
    -- | CR 615.5's additional effect, for a shield whose rider is non-empty; else Nothing.
    --
    -- Copied forward to Parun.Types.ReplacementCandidate and
    -- Parun.Types.Prevention, since the row may be dropped in the very
    -- application that fires it.
    rider :: Maybe PreventionRider.PreventionRider,
    -- | What the INSTALLING resolution's slots named, captured because its bindings end with it.
    --
    -- EMPTY for a row installed outside a resolution, but for a cast
    -- permission's entry rider and a mana rider's. NARROWED to what the row
    -- itself names, so that CR 609.7a can read this map as the objects the
    -- waiting effect refers to; an id baked into the pattern is reported by
    -- Parun.Engine.Resolve.Common.referentsOfReplacement.
    --
    -- REWRITTEN by CR 400.7h: Parun.Engine.Cast.followIntoSpell moves the name
    -- onto the spell a card becomes, and Parun.Engine.Event.Carry.reenter an
    -- EntryR row's onto the permanent that spell becomes (CR 608.3a).
    slots :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    -- | CR 608.2h: the source's CR 607.2d choices as the row was installed.
    --
    -- (data/scenarios/avacyn-guardian-angel-keeps-each-creature-shields-own-colour.json)
    choices :: SourceChoices.SourceChoices
  }
  deriving (Eq, Ord, Show)
