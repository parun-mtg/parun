{-# LANGUAGE Safe #-}

module Parun.Types.Naming where

import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Parun.Types.PlayerId as PlayerId

-- | What a client calls each seat, a seat left out by its number
-- (Parun.Play.Wording.player).
newtype Naming = MkNaming
  { unwrap :: Map.Map PlayerId.PlayerId Text.Text
  }
  deriving (Eq, Show)
