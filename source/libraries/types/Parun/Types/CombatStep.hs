{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.CombatStep where

import qualified Data.Data as Data

data CombatStep
  = BeginningOfCombat
  | DeclareAttackers
  | DeclareBlockers
  | CombatDamage
  | EndOfCombat
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
