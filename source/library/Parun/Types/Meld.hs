{-# LANGUAGE Safe #-}

module Parun.Types.Meld where

import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 701.42a's keyword action, and only it: "to meld the two cards in a meld
-- pair, put them onto the battlefield with their back faces up and combined. The
-- resulting permanent is a single object represented by two cards."
--
-- The EXILE is not part of this. Hanweir Battlements prints "exile them, then
-- meld them", and the exile is the card's own earlier instruction -- an ordinary
-- 'Parun.Types.Effect.MoveToZone' binding both cards to a slot this opcode then
-- names. Keeping the two apart is what makes CR 701.42c come out right without a
-- rollback: "if an effect instructs a player to meld objects that can't be
-- melded, they stay in their current zone", which is rule 701.42c's own Graf Rats
-- example -- when the gate below refuses, this opcode does nothing at all and the
-- cards are left wherever the earlier instruction put them.
--
-- The gate is CR 701.42b's: "only two cards belonging to the same meld pair can
-- be melded. Tokens, cards that aren't meld cards, or meld cards that don't form
-- a meld pair can't be melded." Parun.Engine.Resolve reads it off each named
-- object -- a CARD (CR 108.2, so not a token and not a copy) whose layout is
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
