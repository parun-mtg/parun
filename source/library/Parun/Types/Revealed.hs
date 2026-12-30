{-# LANGUAGE Safe #-}

module Parun.Types.Revealed where

import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.ProjectedCharacteristics as ProjectedCharacteristics
import qualified Parun.Types.RevealCause as RevealCause

-- | CR 701.20a: a player revealed a card, what the reveal was, and the card's
-- characteristics as of the showing.

-- The card's id is routinely dead by the time anything reads this (CR 400.7),
-- so a reader needing a live object must check. It is carried because
-- CR 603.11's linked ability is borne by the very card shown.
data Revealed = MkRevealed
  { player :: PlayerId.PlayerId,
    card :: ObjectId.ObjectId,
    cause :: RevealCause.RevealCause,
    characteristics :: ProjectedCharacteristics.ProjectedCharacteristics
  }
  deriving (Eq, Ord, Show)
