{-# LANGUAGE Safe #-}

module Parun.Types.Plus where

-- | The payload of Parun.Types.Arithmetic's Plus arm: CR 208.2's composition,
-- so a printed 1+* needs no constructor of its own.
--
-- PARAMETRIC in the quantity to break a module cycle: both halves ARE a
-- Quantity and Quantity names this record.
data Plus quantity = MkPlus
  { left :: quantity,
    right :: quantity
  }
  deriving (Eq, Ord, Show)
