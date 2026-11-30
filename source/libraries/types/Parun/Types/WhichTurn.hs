{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.WhichTurn where

import qualified Data.Data as Data

-- | CR 500.1 / 608.2i: which turn's history a tally reads -- the turn in progress, the
-- one before it, whoever's it was ("last turn", Feast on the Fallen), every turn
-- since the perspective's own last one, or the whole game.
data WhichTurn
  = -- | The turn in progress, TurnRegisters.events.
    ThisTurn
  | -- | The turn before it, the newest of History.pastTurns: empty on the
    -- game's first turn.
    --
    -- Unprinted: a discard tally reading this window; Parun.EffectLintSpec's
    -- "no card writes a tally window nothing prints" keeps it out of card data.
    LastTurn
  | -- | CR 608.2i: every turn since the perspective's own most recent turn ended
    -- (Game.ownLastTurn), the live one included -- Marchesa, Resolute Monarch's
    -- "since your last turn".
    --
    -- Unprinted: a Parun.Types.LifeTally, a draw tally or a discard tally
    -- reading this window; Parun.EffectLintSpec's "no card writes a tally
    -- window nothing prints" keeps it out of card data.
    SinceOwnLastTurn
  | -- | CR 608.2i: every turn of this game, the live one included -- Yidaro,
    -- Wandering Monster's "this game".
    --
    -- Unprinted: any tally but a discard tally reading this window;
    -- Parun.EffectLintSpec's "no card writes a tally window nothing prints"
    -- keeps it out of card data.
    ThisGame
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
