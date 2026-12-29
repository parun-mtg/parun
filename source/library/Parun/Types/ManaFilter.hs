{-# LANGUAGE Safe #-}

module Parun.Types.ManaFilter where

import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ProductionTag as ProductionTag

-- | Which of the mana in a pool a card's text is about: Upwelling's "unspent
-- mana" against Omnath, Locus of Mana's "unspent green mana". Also which types
-- CR 106.7's "could produce" admits (Parun.Types.CouldProduce).
--
-- Not a Parun.Types.Filter, whose every atom asks about an object (CR 109.1) or
-- a player, a Parun.Types.ManaUnit being neither. Not CR 106.6's spending
-- restriction either, which is a Filter over the SPELL.
data ManaFilter
  = -- | Every unit in the pool, whatever its type. Upwelling.
    Any
  | -- | CR 106.1a / 106.1b: the units of exactly this type. Omnath, Locus of
    -- Mana's green.
    OfType ManaType.ManaType
  | -- | The complement of OfType: every unit that is not of this type
    -- (Celestial Dawn's "other mana"; Edgewalker's "colored mana", the
    -- complement of colorless).
    NotOfType ManaType.ManaType
  | -- | CR 106.3: the units whose production carried this tag -- Draugr
    -- Necromancer's "mana from snow sources". A bare type carries none, so a
    -- position asking about one (Parun.Types.CouldProduce, a reduction's
    -- confinement) refuses it at decode.
    Produced ProductionTag.ProductionTag
  deriving (Eq, Ord, Show)
