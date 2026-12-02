module Parun.Types.Naming where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Types.PlayerId as PlayerId

-- | What a client calls each seat (#10659): a seat left out is "Player N".
newtype Naming = MkNaming
  { unwrap :: Map.Map PlayerId.PlayerId Text.Text
  }
  deriving (Eq, Show)
