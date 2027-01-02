{-# LANGUAGE Safe #-}

module Parun.Types.CopyOriginal where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CopyPart as CopyPart
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.ObjectRef as ObjectRef

-- | What Parun.Types.BecomeCopy's subject becomes a copy of, or what
-- Parun.Types.CreateCopy's token copies (CR 707.1).
data CopyOriginal card
  = -- | An object in the game (Unstable Shapeshifter's "that creature").
    OfObject ObjectRef.ObjectRef
  | -- | CR 108.1 / 707.2: the card the Oracle reference gives this name.
    Named CardName.CardName
  | -- | CR 201.4 / 108.1: the card with each name chosen for the source, in the Oracle reference.
    ChosenName
  | -- | A card the effect itself defines, whose characteristics are the copiable values.
    Defined card
  | -- | CR 108.1 / 707.2: a random card of the Oracle reference the filter admits, or this part of it.
    --
    -- CreateCopy's tokens each copy a different one (the-disciple-of-nissa-*).
    -- One the filter admits for its back face is copied with that face up
    -- (CR 707.8a).
    AtRandom CopyPart.CopyPart FromReference.FromReference
  | -- | CR 108.1 / 707.2: a card of the Oracle reference the filter admits, the resolving controller choosing.
    Choosing FromReference.FromReference
  deriving (Eq, Ord, Show)
