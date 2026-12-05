{-# LANGUAGE Safe #-}

module Parun.Exceptions.PlayedThrough where

import qualified Control.Exception as Exception

-- | Ends a scenario played through once the page has answered its last.
data PlayedThrough = MkPlayedThrough
  deriving (Show)

instance Exception.Exception PlayedThrough
