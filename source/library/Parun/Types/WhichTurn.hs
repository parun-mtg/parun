{-# LANGUAGE Safe #-}

module Parun.Types.WhichTurn where

-- | CR 500.1 / 608.2i: which turn's history a tally reads -- the turn in progress, the
-- one before it, whoever's it was ("last turn", Feast on the Fallen), every turn
-- since the perspective's own last one, the tallied player's own last turn, or
-- the whole game.
data WhichTurn
  = -- | The turn in progress, Parun.Engine.Turn.eventsThisTurn.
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
  | -- | CR 500.1 / 608.2i: the most recent finished turn of the player the tally
    -- is read for, a fold over players' member (Filter.windowPlayer) --
    -- Arboria's "that player ... during their last turn".
    --
    -- Unprinted: a life, damage, discard or times-happened tally reading this
    -- window; Parun.EffectLintSpec's "no card writes a tally window nothing
    -- prints" keeps it out of card data.
    TheirLastTurn
  | -- | CR 608.2i: every turn of this game, the live one included -- Yidaro,
    -- Wandering Monster's "this game".
    --
    -- Unprinted: any tally but a discard tally or a Mutated or
    -- CastFromCommandZone times-happened tally reading this window;
    -- Parun.EffectLintSpec's "no card writes a tally window nothing prints"
    -- keeps it out of card data.
    ThisGame
  deriving (Bounded, Enum, Eq, Ord, Show)
