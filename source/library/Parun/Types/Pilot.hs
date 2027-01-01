{-# LANGUAGE Safe #-}

module Parun.Types.Pilot where

import qualified Parun.Types.BotPlay as BotPlay

-- | Who answers for a seat.
data Pilot
  = -- | A player on the page, or whoever speaks the line protocol.
    Person
  | -- | The goldfish (Parun.Play.Game.goldfish).
    Goldfish
  | -- | The random bot (Parun.Play.Game.bot).
    Random
  | -- | The search bot (Parun.Play.Search), playing so.
    Search BotPlay.BotPlay
  deriving (Eq, Ord, Show)
