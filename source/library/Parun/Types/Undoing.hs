{-# LANGUAGE Safe #-}

module Parun.Types.Undoing where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId

-- | Why CR 734.1 reversed a cast, an activation or a combat declaration.
data Undoing
  = -- | A choice announced for it made the proposal illegal (CR 601.2e, 601.6).
    IllegalProposal
  | -- | Its total cost was not paid (CR 601.2h, 508.1j, 509.1f).
    UnpaidCost
  | -- | It broke a combat restriction or requirement, leaving home these creatures a requirement of their own says attack (CR 508.1c, 508.1d, 509.1b, 509.1c).
    IllegalDeclaration (Set.Set ObjectId.ObjectId)
  | -- | It repeated a game choice a fragmented loop had already made (CR 733.3).
    RepeatedLoop
  deriving (Eq, Ord, Show)
