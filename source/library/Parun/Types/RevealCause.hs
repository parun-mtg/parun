{-# LANGUAGE Safe #-}

module Parun.Types.RevealCause where

import qualified Parun.Types.DrawnUnder as DrawnUnder
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordCost as KeywordCost

-- | CR 701.20a: why a reveal happened, carried by Parun.Types.GameEvent's
-- Revealed. Miracle's linked trigger (CR 702.94a, CR 603.11) and Rowen's
-- "whenever you reveal a basic land card this way" (CR 607.2h) may not fire
-- when some other effect shows the same card.
data RevealCause
  = -- | CR 701.20a's plain reveal, whatever asked for it: a search's "reveal it",
    -- an activation cost paid from a hidden zone, a library's top card turned
    -- face up.
    Ordinary
  | -- | CR 702.94a / CR 121.9 / 702.94b: revealed from a hand AS IT WAS DRAWN,
    -- under the miracle ability with this cost, whose linked trigger alone it
    -- fires (CR 607.2h).
    ForMiracle (KeywordCost.KeywordCost Keyword.Keyword)
  | -- | CR 603.11 / 607.2h / 121.8: revealed from a hand as it was drawn, or once
    -- CR 121.8's cast was done, under the draw-time reveal
    -- (PlayerEffect.RevealsDraw) of the payload's object, whose triggers alone
    -- it fires (Rowen).
    AsDrawnUnder DrawnUnder.DrawnUnder
  | -- | CR 708.9: a face-down permanent, revealed by its owner as it leaves the
    -- battlefield.
    LeavingFaceDown
  | -- | CR 708.9: a face-down component of a face-up merged permanent, revealed
    -- by its owner as the permanent leaves the battlefield, its owner leaves the
    -- game, or the game ends. Not LeavingFaceDown, since the permanent itself
    -- is face up.
    LeavingFaceDownComponent
  | -- | CR 708.9: a face-down spell, revealed by its owner as it leaves the stack
    -- for anywhere but the battlefield, or as its owner leaves the game.
    FaceDownSpell
  deriving (Eq, Ord, Show)
