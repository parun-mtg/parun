{-# LANGUAGE Safe #-}

module Parun.Types.PayOffer where

import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.ModeIndex as ModeIndex
import qualified Parun.Types.Recipient as Recipient

-- | Which offer an object is making, so the payer can tell one offer from
-- another.
data PayOffer
  = -- | A clause's own gate, by CR 608.2e's mode and clause ordinals.
    AtClause ModeIndex.ModeIndex ClauseIndex.ClauseIndex
  | -- | A CR 608.2f loop's gate, offered once per member (Cleansing's "for each
    -- land ... unless any player pays 1 life").
    ForMember Recipient.Recipient
  | -- | A draw replacement's offer (CR 614.6), Zur's Weirding's "any other player
    -- may pay 2 life"; the offering object is the replacement's source.
    InsteadOfDraw
  | -- | CR 508.1j / 509.1f: the combat toll the offering object imposes, asked of
    -- the payer only where another player chose the creature owing it (Odric,
    -- Master Tactician's ruling).
    CombatToll
  | -- | CR 118.12: an instruction's own gate on the copies it made (Maelstrom
    -- Archangel Avatar's "You may pay {3}").
    ForCopies
  | -- | CR 118.12 / 608.2d: a repeated process's cost to go again (Shrouded
    -- Lore's "You may pay {B}. If you do, repeat this process").
    ToRepeat
  deriving (Eq, Ord, Show)
