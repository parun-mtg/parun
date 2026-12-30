{-# LANGUAGE Safe #-}

module Parun.Types.ConjureCards where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.ObjectRef as ObjectRef

-- | Which card an Alchemy conjure creates. Digital-only, so there is no rule to cite.
data ConjureCards card
  = -- | Candidates written out in the card file, one picked as Conjure.selection says.
    Written (NonEmpty.NonEmpty card)
  | -- | Duplicates of each object the ref names, minted from its copiable values; no tokens.
    Duplicate ObjectRef.ObjectRef
  | -- | A card of the Oracle card reference (CR 108.1) the filter admits.
    Reference FromReference.FromReference
  deriving (Eq, Ord, Show)

-- | The candidates written out in the card file, for every walk over an
-- opcode's nested card data: the round trip, CR 612.1's text change, and the
-- lints that ask which faces a card mints.
written :: ConjureCards card -> [card]
written cards = case cards of
  Written xs -> NonEmpty.toList xs
  Duplicate _ -> []
  Reference _ -> []
