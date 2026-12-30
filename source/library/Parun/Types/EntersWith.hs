{-# LANGUAGE Safe #-}

module Parun.Types.EntersWith where

import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.WithCounters as WithCounters

-- | CR 614.1c's as-enters clause where it grants keywords, quoted abilities or
-- creature types (joining the entrant's own, CR 205.1b), and the counters the
-- same printed sentence places.
--
-- One payload for both halves: as two rows, CR 616.1 would offer the entrant's
-- controller an order the card does not have.
--
-- A grant is required: a sentence placing counters alone is
-- EntryRewrite.WithCounters.
--
-- Unprinted: an entry clause adding a non-creature subtype and nothing else
-- (Scryfall o:"enters" o:"in addition to its other types", 2026-12-06);
-- Parun.Codec.EntersWith rejects one.
data EntersWith ability = MkEntersWith
  { counters :: Maybe WithCounters.WithCounters,
    keywords :: Set.Set Keyword.Keyword,
    abilities :: Seq.Seq ability,
    creatureTypes :: Set.Set Subtype.Subtype
  }
  deriving (Eq, Ord, Show)
