{-# LANGUAGE Safe #-}

module Parun.Types.ExchangeCardZones where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 701.12d: the one card each ref names exchange zones.
data ExchangeCardZones = MkExchangeCardZones
  { -- | One side; a ref naming no card or several exchanges nothing.
    one :: ObjectRef.ObjectRef,
    -- | The other side, asked only once `one` has named its card.
    other :: ObjectRef.ObjectRef
  }
  deriving (Eq, Ord, Show)
