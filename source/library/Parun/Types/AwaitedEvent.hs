{-# LANGUAGE Safe #-}

module Parun.Types.AwaitedEvent where

import qualified Parun.Types.AwaitedRoll as AwaitedRoll
import qualified Parun.Types.PlayerId as PlayerId

-- | An event naming no object that brings a moved or phased-out object back,
-- as a seat sees it (Parun.Types.ObjectView.awaiting): the arms of
-- Parun.Types.ReturnEnding that Parun.Types.ObjectLink.ReturnsWhenLeaves
-- doesn't cover.
data AwaitedEvent
  = -- | CR 610.3 / 726: an opponent of that player becomes the monarch.
    OpponentCrowned PlayerId.PlayerId
  | -- | CR 610.4 / 901.11: a player planeswalks.
    Planeswalked
  | -- | CR 610.4 / 706.2: a die roll comes out so.
    DieRolled AwaitedRoll.AwaitedRoll
  deriving (Eq, Ord, Show)
