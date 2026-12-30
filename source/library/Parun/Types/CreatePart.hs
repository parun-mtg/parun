{-# LANGUAGE Safe #-}

module Parun.Types.CreatePart where

import qualified Parun.Types.Quantity as Quantity

-- | One kind of token a Parun.Types.Create instruction makes, all of whose
-- kinds are a single action (CR 608.2f).
data CreatePart card = MkCreatePart
  { quantity :: Quantity.Quantity,
    card :: card
  }
  deriving (Eq, Ord, Show)
