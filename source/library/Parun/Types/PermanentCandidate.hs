{-# LANGUAGE Safe #-}

module Parun.Types.PermanentCandidate where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InstanceOrdinal as InstanceOrdinal
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.ReplacementProvenance as ReplacementProvenance

-- | CR 614.5's identity for a permanent's STATIC replacement ability: the
-- source, where the row came from, the effect VALUE, and the ordinal among
-- equals.
--
-- The provenance is part of the identity: a card printing exactly the row
-- CR 702.16e mints for protection it also has would otherwise collapse the two
-- instances into one opportunity (CR 614.5).
data PermanentCandidate = MkPermanentCandidate
  { source :: ObjectId.ObjectId,
    provenance :: ReplacementProvenance.ReplacementProvenance,
    effect :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    ordinal :: InstanceOrdinal.InstanceOrdinal,
    -- | CR 612.5: the object this row's text box is printed on; Nothing for the source's own text.
    textBox :: Maybe ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
