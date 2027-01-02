{-# LANGUAGE Safe #-}

module Parun.Types.ExiledCopy where

import qualified Parun.Types.ObjectId as ObjectId

-- | Why a copy of a card outlasts CR 704.5e in exile (Parun.Engine.Prepare.copyStands).
data ExiledCopy
  = -- | CR 723.3c: minted for this prepared permanent, and there while that stays prepared.
    PreparedFor ObjectId.ObjectId
  | -- | CR 101.1: created there by an effect, and there while it has suspend.
    Suspended
  deriving (Eq, Ord, Show)
