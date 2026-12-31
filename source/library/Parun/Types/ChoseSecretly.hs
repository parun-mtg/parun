{-# LANGUAGE Safe #-}

module Parun.Types.ChoseSecretly where

import qualified Data.Set as Set
import qualified Parun.Types.AnnouncedChoice as AnnouncedChoice
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.SecretChoice as SecretChoice

-- | A secret choice was made.
data ChoseSecretly = MkChoseSecretly
  { choice :: SecretChoice.SecretChoice,
    -- | The players it was shown to: the chooser and whoever controls them (CR 724.4).
    audience :: Set.Set PlayerId.PlayerId,
    -- | Every choice on offer, the one made among them.
    among :: !(Set.Set AnnouncedChoice.AnnouncedChoice)
  }
  deriving (Eq, Ord, Show)
