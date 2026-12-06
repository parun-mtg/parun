{-# LANGUAGE Safe #-}

module Parun.Types.EntersWith where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1c's as-enters clause where it names KEYWORDS, QUOTED ABILITIES or
-- CREATURE TYPES, and the counters the same printed sentence places --
-- Voidpouncer's "it enters with two +1/+1 counters and a trample counter on it
-- and with haste", Degavolver's "it enters with two +1/+1 counters on it and
-- with 'Pay 3 life: Regenerate this creature.'", Master Biomancer's "enters with
-- ... +1/+1 counters on it ... and as a Mutant in addition to its other types".
--
-- ONE payload for both halves because CR 616.1 counts replacement EFFECTS and a
-- printed sentence is one: two rows are two candidates, which offers the entering
-- permanent's controller an order the card does not have. Parun.Types.WithCounters
-- makes the same argument one level down, across the counter kinds of one
-- sentence.
--
-- A grant is required and the counters are not, which is what keeps the two
-- spellings disjoint: a sentence that places counters and grants nothing is
-- EntryRewrite.WithCounters, and this is that sentence's grant-bearing shape.
-- Parun.Codec.EntersWith rejects a payload granting none of the three, so the
-- overlap is unsayable on the wire as well.
--
-- Creature types only, joining the entrant's own (CR 205.1b).
--
-- Unprinted: an entry clause adding a non-creature subtype and nothing else
-- (Scryfall o:"enters" o:"in addition to its other types", 2026-12-06: Displaced
-- Dinosaurs' is the nearest, and it also sets a card type and power and
-- toughness); Parun.Codec.EntersWith rejects one.
--
-- Parametric in the ABILITY for Parun.Types.CopyException's reason: a quoted
-- ability is a Parun.Types.GrantedAbility, which this module cannot name.
data EntersWith ability = MkEntersWith
  { counters :: Maybe WithCounters.WithCounters,
    keywords :: Set.Set Keyword.Keyword,
    abilities :: Seq.Seq ability,
    creatureTypes :: Set.Set Subtype.Subtype
  }
  deriving (Eq, Ord, Show)
