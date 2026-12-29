{-# LANGUAGE Safe #-}

module Parun.Types.ManaSpending where

import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaFilter as ManaFilter

-- | CR 118.14: how one player may spend mana toward ONE cost -- ordinarily as
-- the mana is, and under an effect that says so, as though it were mana of
-- any type.
--
-- CR 609.4b: it changes neither the cost nor what mana was actually spent, so
-- this never reaches a ManaCost or a Parun.Types.ManaUnit: Parun.Engine.Mana
-- applies AnyType to the DEMANDS a cost resolves into and AnyColor to the
-- SUPPLY each unit offers.
--
-- Not a per-PLAYER setting: rule 118.14's last sentence scopes the permission
-- to the spells cast under the effect that granted it, so it rides that effect.
-- The per-player half of CR 609.4b is Parun.Types.SpendManaAsThough (Celestial
-- Dawn, which says different things about two manas of one pool; Vizier of the
-- Menagerie, re-read live, CR 611.3a). AnyColor speaks about the units its
-- filter names, so Parun.Engine.Mana.withSpending turns it into that type's
-- clause for the cast.
data ManaSpending
  = -- | The default, and every cost in the game that no effect has spoken about:
    -- a demand for red mana is served by red mana.
    AsProduced
  | -- | CR 118.14's "mana of any type can be spent to pay that cost" (CR
    -- 106.1b).
    --
    -- TYPES only: CR 107.4h's {S} asks where the mana came from, so a snow
    -- demand still wants a snow supply under this permission
    -- (Parun.Engine.Mana.relax).
    AnyType
  | -- | CR 609.4b's "as though it were mana of any color" (The Ruinous Powers),
    -- said of the mana the filter names: Any for every mana, Draugr
    -- Necromancer's "mana from snow sources" a Produced one.
    AnyColor ManaFilter.ManaFilter
  | -- | CR 609.4b: AnyType over the symbols of a total cost that this mana cost
    -- accounts for (North Star's "to pay that spell's mana cost"), and the
    -- permission's own AnyColor filter, if any, over the rest. Made by
    -- Parun.Engine.Cast for one cast; no card writes it.
    AnyTypeOn ManaCost.ManaCost (Maybe ManaFilter.ManaFilter)
  deriving (Eq, Ord, Show)
