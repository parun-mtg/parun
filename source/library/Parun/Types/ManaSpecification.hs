{-# LANGUAGE Safe #-}

module Parun.Types.ManaSpecification where

import qualified Data.Set as Set
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag

-- | CR 106.12a's "or is tapped for mana of a specified type": which mana a tap
-- has to have produced for the ability to trigger. The narrowing half of
-- Parun.Types.TappedForManaTrigger, beside its subject and its player. Also
-- which mana may pay for an activation (Parun.Types.ActivationRestriction.SpendOnly),
-- for a spell cast for an alternative cost (Parun.Types.AlternativeCost.spendOnly)
-- or for a spell however it is cast (Parun.Types.CastingRestriction.SpendOnly).
--
-- A SPECIFICATION and not a Parun.Types.ManaProduction, which the AddMana opcode
-- carries: that type says how an effect DECIDES the mana it adds, and two of its
-- arms (AnyColor, SnowSymbol) mean nothing asked of mana already in a pool. This
-- one is a predicate over what a resolution produced.
data ManaSpecification
  = -- | CR 106.12a's first half, "is tapped for mana": no narrowing at all, so
    -- any mana the activation produced fires the ability -- Autumn Willow,
    -- Harmony.
    AnyMana
  | -- | CR 607.2d's link, read off the triggered ability's own object: Gauntlet
    -- of Power's "whenever a basic land is tapped for mana of the chosen color",
    -- linked to its "As this artifact enters, choose a color".
    --
    -- A permanent with no colour chosen narrows to nothing rather than to every
    -- colour, Parun.Engine.Production.produced's posture for ManaProduction.Chosen
    -- and for its reason: inventing one would be the engine making a player's
    -- choice.
    ChosenColor
  | -- | CR 106.1b: mana of this printed type -- Crimson Hellkite's "red mana",
    -- Ultima, Origin of Oblivion's "for {C}".
    OfType ManaType.ManaType
  | -- | CR 106.3: mana whose source carried every one of these production
    -- tags -- Security Rhox's "mana produced by Treasures", Imperiosaur's "by
    -- basic lands" (basic and land, CR 205.4c).
    ProducedBy (Set.Set ProductionTag.ProductionTag)
  | -- | CR 601.2h: no mana at all -- Hogaak, Arisen Necropolis's "You can't
    -- spend mana to cast this spell".
    NoMana
  deriving (Eq, Ord, Show)
