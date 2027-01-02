{-# LANGUAGE Safe #-}

module Parun.Types.NinjutsuVariant where

-- | Which ninjutsu ability (CR 702.49) a printing has.
data NinjutsuVariant
  = -- | CR 702.49a: ninjutsu, functioning only from a hand.
    Plain
  | -- | CR 702.49d: commander ninjutsu, functioning from a hand or the command zone.
    Commander
  | -- | CR 702.49d / 903.8: commander ninjutsu that owes the commander tax (Monet).
    FixedCommander
  | -- | Library ninjutsu: only while searching the library it is in (Panglacial Shinobi).
    Library
  deriving (Bounded, Enum, Eq, Ord, Show)
