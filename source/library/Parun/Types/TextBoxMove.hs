{-# LANGUAGE Safe #-}

module Parun.Types.TextBoxMove where

-- | CR 612.5: how an effect moves the text boxes of the objects it affects.
data TextBoxMove
  = -- | The two objects exchange their text boxes.
    Exchange
  | -- | The effect's source gains each object's text box beside its own, and the object loses it.
    Steal
  deriving (Bounded, Enum, Eq, Ord, Show)
