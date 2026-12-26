{-# LANGUAGE Safe #-}

-- How an instruction or a player's action is put.
module Parun.Oracle.Syntax.Mood where

-- | How an instruction is put.
data Mood
  = -- | On its own: "you gain 3 life", "target creature gets +1/+1".
    Stated
  | -- | After "you may": "gain 3 life".
    Offered
  | -- | After "you may have": "target creature get +1/+1".
    Had
  deriving (Bounded, Enum, Eq, Show)

-- | A verb form: an instruction to you, or a statement about someone.
data Person
  = Imperative
  | Second
  | Third
  | -- | "You may have target player draw".
    Bare
  deriving (Bounded, Enum, Eq, Show)
