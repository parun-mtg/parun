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

-- | One replacement effect instance as the CR 616.1 loop sees it. `origin`
-- rides here rather than on ReplacementEffect because CR 614.15 is about which
-- ability CREATED an effect.
data ReplacementCandidate = MkReplacementCandidate
  { identity :: CandidateId.CandidateId,
    effect :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    source :: ObjectId.ObjectId,
    -- | CR 109.5's "you"; Nothing, matching nothing, once a static ability's source has left.
    controller :: Maybe PlayerId.PlayerId,
    -- | CR 614.3: a FLOATING row's expiry and uses; Nothing for a permanent's static ability.
    --
    -- Two rows equal in `effect` but unequal here are NOT interchangeable: only
    -- the one that applied is spent (CR 614.10a).
    lifetime :: Maybe (Expiry.Expiry, Uses.Uses),
    origin :: ReplacementOrigin.ReplacementOrigin,
    -- | CR 702.88a / 716.3d: copied off a FLOATING row; Nothing for a permanent's.
    spellExile :: Maybe SpellExile.SpellExile,
    -- | CR 615.5's additional effect; Nothing for all but a prevention that prints one.
    rider :: Maybe PreventionRider.PreventionRider,
    -- | The installing resolution's bindings, or a permanent's source's cost record (CR 400.7d).
    slots :: Map.Map SlotName.SlotName (Set.Set Recipient.Recipient),
    -- | CR 608.2h: a stored effect's baked source choices; Nothing reads `source`'s own live.
    choices :: Maybe SourceChoices.SourceChoices
  }
  deriving (Eq, Ord, Show)
