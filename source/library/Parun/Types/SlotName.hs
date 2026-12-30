{-# LANGUAGE Safe #-}

module Parun.Types.SlotName where

import qualified Data.Text as Text

-- | The name of a binding slot. Targets, modes, X and a cost payment's own
-- bindings all share this one namespace.
newtype SlotName = MkSlotName
  { unwrap :: Text.Text
  }
  deriving (Eq, Ord, Show)
