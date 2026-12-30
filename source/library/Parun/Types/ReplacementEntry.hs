{-# LANGUAGE Safe #-}

module Parun.Types.ReplacementEntry where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.ReplacementEffect as ReplacementEffect
import qualified Parun.Types.SpellExile as SpellExile

-- | CR 616.1: ONE CANDIDATE of the choice of which applicable replacement or
-- prevention effect to apply next, as the player being asked is shown it.
--
-- EQUAL ENTRIES must IMPLY INTERCHANGEABLE CANDIDATES
-- (Parun.Engine.Replacement.choose's `distinguishing`). Two candidates alike
-- here could differ in a dropped field (`lifetime`, `controller`, `rider`) only
-- where one source installed two floating rows of one effect, and `origin` is
-- constant across the bucket.
--
-- `effect` is the DISCRIMINATOR between two applicable replacements on one
-- source in one bucket.
data ReplacementEntry = MkReplacementEntry
  { source :: ObjectId.ObjectId,
    effect :: ReplacementEffect.ReplacementEffect Card.Card (GrantedAbility.GrantedAbility Card.Card) (Effect.Effect Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 702.88a / 716.3d: what tells rebound's exile of a spell from its Adventure's.
    spellExile :: Maybe SpellExile.SpellExile
  }
  deriving (Eq, Ord, Show)
