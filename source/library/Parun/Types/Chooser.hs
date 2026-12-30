{-# LANGUAGE Safe #-}

module Parun.Types.Chooser where

import qualified Parun.Types.SlotName as SlotName

-- | Who announces a choice an effect offers as it is applied (CR 608.2d), for
-- Parun.Types.ObjectRef's ChosenCardInGraveyard. Several choosers announce in
-- APNAP order (CR 608.2e, CR 101.4), each picking the ref's own count.
data Chooser
  = -- | CR 608.2c: the resolving controller, choosing once across every graveyard the scope names.
    TheController
  | -- | Each player in scope, choosing the ref's count in their own graveyard, or all (CR 609.3).
    EachInScope
  | -- | The resolving controller, choosing once in each graveyard the scope names (CR 608.2c).
    TheControllerInEach
  | -- | The one player a slot names, choosing once across the graveyards (CR 608.2c, 608.2d).
    BoundInSlot SlotName.SlotName
  deriving (Eq, Ord, Show)
