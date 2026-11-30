{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.ColorlessOption where

import qualified Data.Data as Data

-- | CR 105.2c: whether a choice of colours also offers colorless, which is no
-- colour.
data ColorlessOption
  = -- | Only colours (Gods Willing).
    ColorsOnly
  | -- | Colorless beside the colours ("colorless or the color of your choice", Angelic Intervention).
    OrColorless
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
