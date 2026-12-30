{-# LANGUAGE Safe #-}

module Parun.Types.Exponentiation where

-- | The payload of Parun.Types.Arithmetic's Exponentiation arm: a base raised
-- to an exponent (CR 107.1).
data Exponentiation quantity = MkExponentiation
  { base :: quantity,
    exponent :: quantity
  }
  deriving (Eq, Ord, Show)
