{-# LANGUAGE Safe #-}

module Parun.Types.EntryRun where

-- | When, and by whom, Parun.Types.EntryRewrite's RunEffects runs its effects.
data EntryRun
  = -- | CR 614.1c: as it enters, by its controller, held off the battlefield.
    AsEnters
  | -- | CR 614.1c: by its controller, once it has entered but in the same event.
    Alongside
  | -- | CR 614.1a / 110.2a: after it enters, by the player who put it there.
    ThenByPutter
  deriving (Bounded, Enum, Eq, Ord, Show)
