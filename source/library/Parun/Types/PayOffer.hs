{-# LANGUAGE Safe #-}

module Parun.Types.PayOffer where

import qualified Numeric.Natural as Natural
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Recipient as Recipient

-- | Which offer an object is making, so the payer can tell one offer from another.
data PayOffer
  = -- | A clause's own gate, by CR 608.2e's mode and clause ordinals.
    AtClause ModeIndex.ModeIndex ClauseIndex.ClauseIndex
  | -- | A CR 608.2f loop's gate, offered once per member.
    ForMember Recipient.Recipient
  | -- | A CR 608.2c loop over numbers' gate, offered once per number.
    ForNumber Natural.Natural
  | -- | CR 614.6: a draw replacement's offer; the offering object is the replacement's source.
    InsteadOfDraw
  | -- | CR 701.23: a price on searching a library, asked as the search would begin.
    ToSearch
  | -- | CR 508.1j / 509.1f: a combat toll, asked if another player chose the creature owing it.
    CombatToll
  | -- | CR 118.12: an instruction's own gate.
    OfInstruction
  deriving (Eq, Ord, Show)
