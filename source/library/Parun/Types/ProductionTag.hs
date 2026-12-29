{-# LANGUAGE Safe #-}

module Parun.Types.ProductionTag where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

-- | A fact about the EVENT that produced one unit of mana, captured as the mana
-- is added and carried by the unit for as long as it exists. The CLOSED half of
-- the two collections Parun.Types.ManaUnit grows, whose header says why they
-- are kept apart. The engine determines everything here from the production
-- event, so casing on it is like casing on a Phase, never on an effect's
-- identity.
data ProductionTag
  = -- | CR 106.3 / 205.4a: the mana's source was a permanent with that
    -- supertype: snow for {S} (CR 107.4h), basic for half of Imperiosaur's
    -- "mana produced by basic lands" (CR 205.4c; CardType Land is the other
    -- half). A tag and not a lookup, since mana outlives its source.
    --
    -- Stamped only for the supertypes Parun.Engine.Production.taggedSupertypes
    -- lists.
    Supertype Supertype.Supertype
  | -- | CR 106.3: the mana's source was a permanent with that subtype, "mana
    -- from a Treasure" (Forsworn Paladin).
    --
    -- Stamped only for the subtypes Parun.Engine.Production.taggedSubtypes
    -- lists, which Parun.FilterPositionLintSpec holds every card to.
    Subtype Subtype.Subtype
  | -- | "Mana from an artifact" (Shadow the Hedgehog), "mana from creatures"
    -- (Inga and Esika): the mana's source (CR 106.3) was a permanent with that
    -- card type (CR 205.2a).
    --
    -- Subtype's posture one axis over, and uncoined by the rules for the same
    -- reason. Stamped only for the card types Parun.Engine.Production.taggedCardTypes
    -- lists.
    CardType CardType.CardType
  deriving (Eq, Ord, Show)
