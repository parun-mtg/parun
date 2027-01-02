{-# LANGUAGE Safe #-}

module Parun.Types.Banked where

import qualified Parun.Types.PrintingId as PrintingId

-- | Memory Bank: a card exiled until the end of the match (Parun.Engine.Bank).
data Banked = MkBanked
  { printing :: PrintingId.PrintingId,
    -- | Whether it was banked before this game and its subgames began (Deck.banked).
    earlier :: Bool
  }
  deriving (Eq, Ord, Show)
