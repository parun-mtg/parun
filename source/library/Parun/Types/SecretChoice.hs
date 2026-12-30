{-# LANGUAGE Safe #-}

module Parun.Types.SecretChoice where

import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | What a player secretly chose for an object (A Killer Among Us).
data SecretChoice = MkSecretChoice
  { player :: PlayerId.PlayerId,
    object :: ObjectId.ObjectId,
    choice :: AnnouncedChoice.AnnouncedChoice
  }
  deriving (Eq, Ord, Show)
