{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ExchangeOwnership where

import qualified Data.Data as Data
import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 701.12a / 108.3: the objects each ref names trade owners -- Tempest
-- Efreet's "Exchange ownership of the revealed card and Tempest Efreet".
data ExchangeOwnership = MkExchangeOwnership
  { -- | One side; a ref naming no object, or objects of several owners,
    -- exchanges nothing.
    one :: ObjectRef.ObjectRef,
    -- | The other side.
    other :: ObjectRef.ObjectRef
  }
  deriving (Data.Data, Eq, Ord, Show)
