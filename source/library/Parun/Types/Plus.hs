{-# LANGUAGE Safe #-}

module Parun.Types.Plus where

-- | The payload of Parun.Types.Arithmetic's Plus arm, which composes a printed
-- 1+* (CR 208.2). Parametric in the quantity to break a module cycle.
data Plus quantity = MkPlus
  { left :: quantity,
    right :: quantity
  }
  deriving (Eq, Ord, Show)
