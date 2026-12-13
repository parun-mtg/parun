{-# LANGUAGE Safe #-}

module Parun.Types.ControlDirection where

-- | Which side of a control change a trigger watches. Not a Bool, for
-- Parun.Types.CostDirection's reason.
data ControlDirection
  = -- | CR 603.10d: "when you lose control of" (Khârn, the Betrayer); looks back.
    Loses
  | -- | CR 603.10: "when you gain control of" (Risky Move); does not look back.
    Gains
  deriving (Bounded, Enum, Eq, Ord, Show)
