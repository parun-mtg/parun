{-# LANGUAGE Safe #-}

module Parun.Types.ManaOption where

import qualified Data.Map.Strict as Map
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 106.12: one way to tap a permanent for mana: the cost CR 602.2b makes
-- that activation pay, and the whole yield it adds.
--
-- Compared as values: equal abilities are interchangeable, and two alike in
-- cost and yield but not in themselves are two options, since spending one
-- leaves the other (CR 602.5b). `restrictions` are asked by
-- Parun.Engine.Cost.manaActivations, which has no stack window to gate them in
-- (CR 602.5, CR 605.3b).
data ManaOption = MkManaOption
  { cost :: Cost.Cost Keyword.Keyword,
    restrictions :: [ActivationRestriction.ActivationRestriction],
    -- | CR 602.5b: the ability this route is a selection of, Nothing for CR 305.6's intrinsic one.
    ability :: Maybe (ActivatedAbility.ActivatedAbility Card.Card (GrantedAbility.GrantedAbility Card.Card)),
    -- | CR 106.4: the mana added, keyed by the reference each AddMana names its recipient with.
    --
    -- Not by PlayerId: Parun.Engine.Mana.recipientsOf resolves it at
    -- activation, for payment and supply alike.
    yield :: Map.Map PlayerRef.PlayerRef Mana.Mana,
    -- | CR 608.2c: the clauses in printed order, each with its share of `yield` (none, CR 405.6c).
    steps :: [(Clause.Clause Card.Card (GrantedAbility.GrantedAbility Card.Card), Map.Map PlayerRef.PlayerRef Mana.Mana)],
    -- | CR 109.5: who picks among options alike but for their types, where not the activator.
    chooser :: Maybe PlayerId.PlayerId
  }
  deriving (Eq, Ord, Show)
