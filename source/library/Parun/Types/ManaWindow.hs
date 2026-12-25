{-# LANGUAGE Safe #-}

module Parun.Types.ManaWindow where

import qualified Parun.Types.GameState as GameState
import qualified Parun.Types.ManaActivation as ManaActivation
import qualified Parun.Types.ManaPayment as ManaPayment
import qualified Parun.Types.ManaSegment as ManaSegment
import qualified Parun.Types.PlayerId as PlayerId

-- | A CR 605.3a mana window that has closed, as CR 734.1 needs it to reverse
-- the action it was opened in: whose it was, what they activated, and the
-- states it opened and closed on. Parun.Engine.Cost.reverseIllegal reads it.
--
-- Deliberately no codec: a payment in flight is never serialised.
data ManaWindow = MkManaWindow
  { -- | The player the window was offered to.
    payer :: PlayerId.PlayerId,
    -- | The mana abilities the payer activated in it, nested ones included,
    -- in the order they finished.
    activated :: [ManaActivation.ManaActivation],
    -- | What each of them wrote, oldest first.
    segments :: [ManaSegment.ManaSegment],
    -- | The window's own payment, Nothing unless it paid.
    payment :: Maybe ManaPayment.ManaPayment,
    -- | The state the window opened on.
    opened :: GameState.GameState,
    -- | The state it closed on, before a symbol of the cost was paid.
    closed :: GameState.GameState,
    -- | Not a mana window at all but a stretch of a payment that
    -- CR 734.1 forbids reversing, or of what other players did in the middle of
    -- one (Parun.Engine.Cost.unreversibleStretch): it
    -- stands, and nobody is asked about it.
    unreversible :: Bool
  }
