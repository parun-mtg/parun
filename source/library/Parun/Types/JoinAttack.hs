{-# LANGUAGE Safe #-}

module Parun.Types.JoinAttack where

import qualified Parun.Types.JoinedAttack as JoinedAttack
import qualified Parun.Types.ObjectRef as ObjectRef

-- | What Effect.JoinAttack states is attacking, and what it is attacking
-- (CR 508.4).
data JoinAttack = MkJoinAttack
  { -- | The creatures stated to be attacking.
    creature :: ObjectRef.ObjectRef,
    -- | What each of them is attacking.
    attacked :: JoinedAttack.JoinedAttack
  }
  deriving (Eq, Ord, Show)
