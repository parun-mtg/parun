{-# LANGUAGE Safe #-}

module Parun.Types.Meld where

import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 701.42a's keyword action, and only it. The EXILE Hanweir Battlements
-- prints before it is the card's own earlier instruction, an
-- 'Parun.Types.Effect.MoveToZone' binding both cards to a slot this opcode
-- names, so when the gate refuses, the cards stay where that instruction put
-- them (CR 701.42c).
--
-- The gate is CR 701.42b's, which Parun.Engine.Resolve reads off each named
-- object: a CARD (CR 108.2, so not a token and not a copy) whose layout is
-- 'Parun.Types.Layout.Meld', all sharing one owner, each naming another as its
-- counterpart.
data Meld card ability = MkMeld
  { -- | The cards to meld, which the melding ability has already named -- a slot
    -- an earlier 'Parun.Types.Effect.MoveToZone' bound (CR 400.7j).
    objects :: ObjectRef.ObjectRef,
    -- | The combined back face, INLINE, and interned at resolution, since the
    -- engine has no name-keyed map to resolve a name against. Neither component
    -- prints it (CR 713.1b); the melded permanent has only its characteristics
    -- (CR 713.5c).
    --
    -- Parametric in @card@ for 'Parun.Types.Effect.Effect'\'s reason: card DATA
    -- nested inside card data.
    result :: card,
    -- | How the melded permanent enters (Mishra, Claimed by Gix's "It enters
    -- tapped and attacking"); 'EntryRiders.defaultValue' for every other
    -- printing. Only `tapped` (CR 110.5b) and `attacking` (CR 508.4) are read;
    -- Unprinted: any other rider on a meld, which Parun.EffectLintSpec's "no
    -- Meld carries an entry rider but tapped or attacking" keeps out of card
    -- data.
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability
  }
  deriving (Eq, Ord, Show)
