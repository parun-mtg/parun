{-# LANGUAGE Safe #-}

module Parun.Types.LeftOut where

import qualified Data.Set as Set
import qualified Parun.Types.CombatDeclaration as CombatDeclaration
import qualified Parun.Types.ObjectId as ObjectId

-- | The payload of Parun.Types.Undoing's IllegalDeclaration arm: the creatures a
-- requirement of their own says join this declaration, that it left out (CR
-- 508.1d, 509.1c).
data LeftOut = MkLeftOut
  { declaration :: CombatDeclaration.CombatDeclaration,
    creatures :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
