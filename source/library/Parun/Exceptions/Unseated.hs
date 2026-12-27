{-# LANGUAGE Safe #-}

module Parun.Exceptions.Unseated where

import qualified Control.Exception as Exception

-- | Unwinds the question a seat was asked on the page of its player, a bot's
-- from now on.
data Unseated = MkUnseated
  deriving (Show)

instance Exception.Exception Unseated
