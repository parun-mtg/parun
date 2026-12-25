{-# LANGUAGE Safe #-}

module Parun.Types.ReselectAttack where

import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.ReselectedAttack as ReselectedAttack

-- | What Effect.ReselectAttack moves, and onto what (CR 508.7).
data ReselectAttack = MkReselectAttack
  { -- | The attacking creatures whose target changes.
    creature :: ObjectRef.ObjectRef,
    -- | What each of them is now attacking.
    attacked :: ReselectedAttack.ReselectedAttack
  }
  deriving (Eq, Ord, Show)
