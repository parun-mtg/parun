{-# LANGUAGE Safe #-}

module Parun.Types.PhyrexianPayment where

-- | CR 107.4f: whether a Phyrexian mana symbol is paid with one mana of its
-- colour or 2 life, announced under CR 118.13a, 118.13b or 118.13c. A cost to
-- attack or to block announces the same way (Parun.Engine.Cost.announceToll's
-- reading rather than a rule), and K'rrik, Son of Yawgmoth offers the same two
-- ways for a plain {B} (Parun.Engine.Mana.chooseLifeForSymbols).
--
-- A HYBRID Phyrexian symbol reuses this type: Prompt.AnnounceHybridHalf says
-- WHICH colour its mana way is.
data PhyrexianPayment
  = -- | CR 107.4f: one mana of the symbol's colour.
    PaysMana
  | -- | CR 107.4f: 2 life.
    PaysLife
  deriving (Eq, Ord, Show)
