{-# LANGUAGE Safe #-}

module Parun.Types.WhichTurn where

-- | CR 500.1 / 608.2i: which turn's history a tally reads.
data WhichTurn
  = -- | The turn in progress, Parun.Engine.Turn.eventsThisTurn.
    ThisTurn
  | -- | The turn before it, whoever's it was; empty on the game's first turn.
    --
    -- Unprinted: a discard tally reading this window; Parun.EffectLintSpec's
    -- "no card writes a tally window nothing prints" keeps it out of card data.
    LastTurn
  | -- | CR 608.2i: every turn since the perspective's own last turn ended, the live one included.
    --
    -- Unprinted: a Parun.Types.LifeTally, a draw tally or a discard tally
    -- reading this window; Parun.EffectLintSpec's "no card writes a tally
    -- window nothing prints" keeps it out of card data.
    SinceOwnLastTurn
  | -- | CR 500.1 / 608.2i: the most recent finished turn of the player the tally is read for.
    --
    -- Unprinted: a life, damage, discard or times-happened tally reading this
    -- window; Parun.EffectLintSpec's "no card writes a tally window nothing
    -- prints" keeps it out of card data.
    TheirLastTurn
  | -- | CR 608.2i: every turn of this game, the live one included.
    --
    -- Unprinted: any tally but a discard tally, one of life gained, or an
    -- Attacked, Mutated or CastFromCommandZone times-happened tally reading this
    -- window;
    -- Parun.EffectLintSpec's "no card writes a tally window nothing prints"
    -- keeps it out of card data.
    ThisGame
  deriving (Bounded, Enum, Eq, Ord, Show)
