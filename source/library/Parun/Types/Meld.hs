{-# LANGUAGE Safe #-}

module Parun.Types.Meld where

import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Quantity as Quantity

-- | CR 701.42a: meld the named cards, which CR 701.42b judges. A card's "exile
-- them" is its own earlier instruction, so cards that can't be melded stay
-- where that put them (CR 701.42c).
data Meld card ability = MkMeld
  { -- | CR 400.7j: the cards to meld, as a slot an earlier 'Parun.Types.Effect.MoveToZone' bound.
    objects :: ObjectRef.ObjectRef,
    -- | The combined back face, inline: neither card prints it (CR 713.1b), and no map holds names.
    --
    -- Nothing is no meld but "combined into one creature", of any cards named,
    -- with the values Parun.Engine.Projection.View.withCombined gives.
    result :: Maybe card,
    -- | How the melded permanent enters (Mishra, Claimed by Gix's "It enters
    -- tapped and attacking"); 'EntryRiders.defaultValue' for every other
    -- printing. Only `tapped` (CR 110.5b) and `attacking` (CR 508.4) are read;
    -- Unprinted: any other rider on a meld, which Parun.EffectLintSpec's "no
    -- Meld carries an entry rider but tapped or attacking" keeps out of card
    -- data.
    riders :: EntryRiders.EntryRiders Quantity.Quantity ability
  }
  deriving (Eq, Ord, Show)
