{-# LANGUAGE Safe #-}

module Parun.Types.ExchangeCardZones where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 701.12d: the one card each ref names exchange zones.
data ExchangeCardZones = MkExchangeCardZones
  { -- | One side; a ref naming no card or several exchanges nothing.
    --
    -- It may be a card a search holds outside the game, where `other` then goes (CR 400.11).
    one :: ObjectRef.ObjectRef,
    -- | The other side, asked only once `one` has named its card.
    other :: ObjectRef.ObjectRef,
    -- | Whether `one`, a permanent, stays the object it is as `other`'s card takes its place (Mary O'Kill).
    inPlace :: Bool
  }
  deriving (Eq, Ord, Show)
