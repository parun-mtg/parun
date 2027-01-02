{-# LANGUAGE Safe #-}

module Parun.Types.ModeListing where

-- | CR 700.2: how a payload of several modes prints them.
data ModeListing
  = -- | A bulleted list, each mode an instruction of its own.
    Bulleted
  | -- | A bulleted list whose chosen modes together describe one object (Outlaws' Merriment).
    --
    -- Not implemented: an effect changing how many of these are chosen, which
    -- would combine them (#16977).
    Combined
  | -- | Alternatives in no bulleted list, so neither modes nor modal (Phyrexian Splicer).
    Unlisted
  deriving (Bounded, Enum, Eq, Ord, Show)
