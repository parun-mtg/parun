{-# LANGUAGE Safe #-}

module Parun.Types.RequiredDefender where

import qualified Parun.Types.CardName as CardName

-- | CR 508.1d: whom a printed attacking requirement says the creature has to
-- attack, named by relation to the permanent printing it.
--
-- An arm may name several players, and attacking any one of them obeys it.
data RequiredDefender
  = -- | CR 108.4 / 303.4m: the controller of the OBJECT the source is attached to; else nobody.
    ControllerOfAttached
  | -- | CR 109.5 / 102.3: each opponent of the source's controller tied for the most life.
    OpponentWithMostLife
  | -- | CR 109.5 / 306.6: the source's controller and their planeswalkers, never a battle.
    --
    -- (data/scenarios/combat-cost/cr-508-1d-trove-of-temptation-is-obeyed-by-attacking-its-controller-s-planeswalker-not-carol.json)
    ControllerOrTheirPlaneswalkers
  | -- | CR 109.5 / 905.2b: a player the source's controller noted drafting cards of this name.
    Noted CardName.CardName
  deriving (Eq, Ord, Show)
