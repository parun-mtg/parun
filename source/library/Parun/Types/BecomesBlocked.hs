{-# LANGUAGE Safe #-}

module Parun.Types.BecomesBlocked where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.SlotName as SlotName

-- | What Effect.BecomesBlocked makes blocked creatures, and by what (CR 509.1h).
data BecomesBlocked = MkBecomesBlocked
  { -- | The attacking creatures that become blocked, all at once.
    attackers :: ObjectRef.ObjectRef,
    -- | The creature they are blocked by, whether or not that could block them; Nothing is none.
    by :: Maybe SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
