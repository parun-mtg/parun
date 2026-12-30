{-# LANGUAGE Safe #-}

module Parun.Types.ChooseNewTargets where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.PlayerRef as PlayerRef

-- | CR 115.7c / 115.7d: `chooser` may choose new targets for each spell or
-- ability on the stack `objects` names.
data ChooseNewTargets = MkChooseNewTargets
  { -- | The spells and abilities whose targets may change.
    objects :: ObjectRef.ObjectRef,
    -- | Who chooses; nobody where the reference names none.
    chooser :: PlayerRef.PlayerRef
  }
  deriving (Eq, Ord, Show)
