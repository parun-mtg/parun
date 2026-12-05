{-# LANGUAGE Safe #-}

module Parun.Exceptions.Interrupted where

import qualified Control.Exception as Exception

-- | Waiting given up for what the data channel `heeding` names said.
data Interrupted = MkInterrupted
  deriving (Show)

instance Exception.Exception Interrupted
