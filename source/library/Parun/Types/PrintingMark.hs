{-# LANGUAGE Safe #-}

module Parun.Types.PrintingMark where

-- | One thing a printing has or lacks besides its card, as MTGJSON records it.
-- No characteristic (CR 109.3).
data PrintingMark
  = -- | CR 207.2b: flavor text.
    FlavorText
  | -- | CR 207.2a: reminder text, marked on a creature's printing alone.
    ReminderText
  | -- | The frame of 1993 or of 1997.
    RetroFrame
  | -- | A Booster Fun treatment.
    BoosterFun
  | -- | A playtest card.
    Playtest
  | -- | A language other than English.
    ForeignLanguage
  | -- | Unfinity's acorn stamp, a card no format admits.
    Acorn
  deriving (Bounded, Enum, Eq, Ord, Show)
