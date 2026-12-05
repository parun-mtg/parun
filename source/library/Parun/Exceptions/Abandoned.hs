{-# LANGUAGE Safe #-}

module Parun.Exceptions.Abandoned where

import qualified Control.Exception as Exception

-- | Unwinds a game given up from the home screen.
data Abandoned = MkAbandonedGame
  deriving (Show)

instance Exception.Exception Abandoned
