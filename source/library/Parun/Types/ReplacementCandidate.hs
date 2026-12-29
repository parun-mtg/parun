{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementCandidate where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Types.CandidateId as CandidateId
import qualified Parun.Types.Card as Card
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
import qualified Parun.Types.Uses as Uses

-- | One replacement effect instance as the CR 616.1 loop sees it. `source` is
-- derivable from `identity` but is kept explicit, since every applicability
-- test and the ChooseReplacement payload read it directly.
--
-- `origin` rides here rather than on ReplacementEffect because CR 614.15 is
-- about which ability CREATED an effect. It lets bucketOf answer CR 616.1a
-- without the rules core asking what an effect IS.
data ReplacementCandidate = MkReplacementCandidate
  { identity :: CandidateId.CandidateId,
    effect :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    source :: ObjectId.ObjectId,
    -- | CR 109.5's "you" for this instance: a permanent's static ability
    -- derives it from `source`'s current controller, and a floating row carries
    -- it baked (Parun.Types.ActiveReplacement), since it can outlive its source
    -- (Gather Specimens). Nothing only where a permanent-sourced instance's
    -- source has left the board, which every pattern reading it treats as
    -- matching nothing rather than everything.
    controller :: Maybe PlayerId.PlayerId,
    -- | CR 614.3's "until they're used up or their duration has expired", for a
    -- FLOATING row (expiry, uses). Nothing for a permanent's static ability,
    -- which is re-derived on every iteration and for which
    -- Parun.Engine.Replacement.consume is a no-op.
    --
    -- CR 616.1's choice turns on it: two rows equal in `effect` but unequal
    -- here are NOT interchangeable, since `consume` spends only the one that
    -- applied (CR 614.10a).
    lifetime :: Maybe (Expiry.Expiry, Uses.Uses),
    origin :: ReplacementOrigin.ReplacementOrigin,
    -- | CR 702.88a / 716.3d: copied off a FLOATING row
    -- (Parun.Types.ActiveReplacement); Nothing for a permanent's.
    spellExile :: Maybe SpellExile.SpellExile,
    -- | CR 615.5's additional effect, from whichever of the two segments carries
    -- one: copied off a FLOATING row, or built by
    -- Parun.Engine.Replacement.collect from a permanent's DamageR.riders, whose
    -- environment is the live board rather than a snapshot. Nothing wherever the
    -- effect has no rider, which is every replacement but a prevention that
    -- prints one.
    rider :: Maybe PreventionRider.PreventionRider,
    -- | The installing resolution's slot bindings, copied off a FLOATING row (see
    -- Parun.Types.ActiveReplacement) so this instance's own Filters can be read in
    -- a context that knows them. For a permanent's static replacement ability,
    -- which has no resolution behind it, the objects of its source's CR 400.7d
    -- cost record (Parun.Engine.Binding.paidCostRecord).
    slots :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    -- | CR 608.2h: a stored effect's baked source choices, read in place of
    -- `source`'s own; Nothing reads them live.
    choices :: Maybe SourceChoices.SourceChoices
  }
  deriving (Eq, Ord, Show)
