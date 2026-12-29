{-# LANGUAGE Safe #-}

module Parun.Types.EntersWith where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1c's as-enters clause where it grants KEYWORDS, QUOTED ABILITIES or
-- CREATURE TYPES (joining the entrant's own, CR 205.1b), and the counters the
-- same printed sentence places: Voidpouncer's "it enters with two +1/+1
-- counters and a trample counter on it and with haste".
--
-- ONE payload for both halves because CR 616.1 counts replacement EFFECTS: two
-- rows would offer the entrant's controller an order the card does not have.
--
-- A grant is required: a sentence placing counters alone is
-- EntryRewrite.WithCounters, and Parun.Codec.EntersWith rejects a payload
-- granting nothing.
--
-- Unprinted: an entry clause adding a non-creature subtype and nothing else
-- (Scryfall o:"enters" o:"in addition to its other types", 2026-12-06);
-- Parun.Codec.EntersWith rejects one.
--
-- Parametric in the ABILITY because this module cannot name
-- Parun.Types.GrantedAbility.
data EntersWith ability = MkEntersWith
  { counters :: Maybe WithCounters.WithCounters,
    keywords :: Set.Set Keyword.Keyword,
    abilities :: Seq.Seq ability,
    creatureTypes :: Set.Set Subtype.Subtype
  }
  deriving (Eq, Ord, Show)
