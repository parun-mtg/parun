{-# LANGUAGE Safe #-}

module Parun.Types.ProductionTag where

import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

-- | A fact about the EVENT that produced one unit of mana, captured as the mana
-- is added and carried by the unit for as long as it exists. The engine
-- determines everything here from the production event, so casing on it is like
-- casing on a Phase, never on an effect's identity.
data ProductionTag
  = -- | CR 106.3 / 205.4a: the mana's source was a permanent with that supertype.
    --
    -- A tag and not a lookup, since mana outlives its source. Stamped only for
    -- the supertypes Parun.Engine.Production.taggedSupertypes lists.
    Supertype Supertype.Supertype
  | -- | CR 106.3: the mana's source was a permanent with that subtype.
    --
    -- Stamped only for the subtypes Parun.Engine.Production.taggedSubtypes
    -- lists, which Parun.FilterPositionLintSpec holds every card to.
    Subtype Subtype.Subtype
  | -- | CR 106.3 / 205.2a: the mana's source was a permanent with that card type.
    --
    -- Stamped only for the card types Parun.Engine.Production.taggedCardTypes
    -- lists.
    CardType CardType.CardType
  | -- | CR 106.3 / 106.7: the mana's source could add mana of two or more colors as it made this.
    --
    -- Stamped only in a game a card of which asks
    -- (Parun.Types.KnownPrintings.qualitiesAsked).
    Rainbow
  | -- | CR 106.3 / 119.3: activating or resolving the ability cost the player who got this life.
    --
    -- Stamped once the whole ability has happened (Parun.Engine.Mana.producing),
    -- and only in a game a card of which asks
    -- (Parun.Types.KnownPrintings.asksLifeCost).
    CostLife
  deriving (Eq, Ord, Show)
