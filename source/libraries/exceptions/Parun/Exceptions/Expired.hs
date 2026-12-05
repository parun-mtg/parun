{-# LANGUAGE Safe #-}

module Parun.Exceptions.Expired where

import qualified Control.Exception as Exception

-- | Waiting given up at the deadline `within` set.
data Expired = MkExpired
  deriving (Show)

instance Exception.Exception Expired
