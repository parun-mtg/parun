{-# LANGUAGE Safe #-}

module Parun.Types.EntryBlock where

import qualified Parun.Types.SlotName as SlotName

-- | What a creature put onto the battlefield blocking is blocking (CR 509.4).
data EntryBlock
  = -- | CR 509.4: its controller chooses as it enters.
    Chosen
  | -- | CR 509.4's parenthetical: the attacking creature the slot names.
    Specified SlotName.SlotName
  | -- | CR 509.4: an attacker the object in the slot was blocking, its controller choosing among several.
    --
    -- (docs/decisions/which-creature-a-reverse-ninja-blocks-for-a-blocker-of-several.md)
    SameAs SlotName.SlotName
  deriving (Eq, Ord, Show)
