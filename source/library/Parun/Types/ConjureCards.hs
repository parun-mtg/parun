{-# LANGUAGE Safe #-}

module Parun.Types.ConjureCards where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.ObjectRef as ObjectRef

-- | Which card an Alchemy conjure creates, as 'Parun.Types.ConjureDestination'
-- says where it goes.
--
-- Conjure is digital-only and in no rule of the CR, so the authority for this
-- type is the printed sentence. A sum rather than optional fields on
-- 'Parun.Types.Conjure.Conjure': no printing says two of them.
data ConjureCards card
  = -- | The candidates, each written out in full in the card file. One is a
    -- card the sentence names outright; more than one is the printed spellbook
    -- (Tome of the Infinite), and the conjure picks one of them as
    -- 'Parun.Types.Conjure.selection' says, prompting only for two or more.
    Written (NonEmpty.NonEmpty card)
  | -- | A duplicate of each object the ref names, minted from its copiable
    -- values (@docs\/design.md@ section 2.8), so a Clone that is a copy of an
    -- Ornithopter duplicates as an Ornithopter. A card that outlives the
    -- original, unlike 'Parun.Types.Effect.CreateCopy''s token.
    -- 'Parun.Types.Conjure.quantity' still counts, per object named.
    Duplicate ObjectRef.ObjectRef
  | -- | A card of the Oracle card reference (CR 108.1) the filter admits (Fear
    -- of Change\'s "conjure a random creature card with mana value X").
    Reference FromReference.FromReference
  deriving (Eq, Ord, Show)

-- | The candidates written out in the card file, and none for a duplicate, whose
-- card is read off the board, or for a reference pick, whose card is not card
-- data at all. The channel every walk over an opcode\'s NESTED
-- CARD DATA needs -- the round trip, CR 612.1\'s text change, and the lints that
-- ask which faces a card mints -- and a plain list rather than a derived
-- 'Foldable', which Haskell2010 has no deriving clause for.
written :: ConjureCards card -> [card]
written cards = case cards of
  Written xs -> NonEmpty.toList xs
  Duplicate _ -> []
  Reference _ -> []
