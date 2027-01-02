{-# LANGUAGE Safe #-}

module Parun.Types.Color where

-- | CR 105.1's five colors, then the colors in no list, each beside a card
-- printing it. No Enum or Bounded: a list of colors is 'five'.
data Color
  = White
  | Blue
  | Black
  | Red
  | Green
  | -- The unlisted colors.
    Gold -- Sword of Dungeons & Dragons' token
  | Pink -- Gift Shop's token
  deriving (Eq, Ord, Show)

-- | CR 105.1: the five colors.
five :: [Color]
five = [White, Blue, Black, Red, Green]

-- | Every color, the unlisted ones last: what card data can write.
every :: [Color]
every = five <> [Gold, Pink]
