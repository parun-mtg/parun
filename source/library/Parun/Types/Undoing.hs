{-# LANGUAGE Safe #-}

module Parun.Types.Undoing where

import qualified Parun.Types.LeftOut as LeftOut

-- | Why CR 734.1 reversed an action at priority or a combat declaration.
data Undoing
  = -- | A choice announced for it made the proposal illegal (CR 601.2e, 601.6).
    IllegalProposal
  | -- | Its total cost was not paid (CR 601.2h, 116.2, 508.1j, 509.1f).
    UnpaidCost
  | -- | It broke a combat restriction or requirement, leaving out the creatures a requirement of their own says join it (CR 508.1c, 508.1d, 509.1b, 509.1c).
    IllegalDeclaration LeftOut.LeftOut
  | -- | It repeated a game choice a fragmented loop had already made (CR 733.3).
    RepeatedLoop
  deriving (Eq, Ord, Show)
