{-# LANGUAGE Safe #-}

module Parun.Types.Milled where

import qualified Data.Sequence as Seq
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.17a: a player milled cards -- who milled, and WHICH cards were
-- milled, as the incarnations CR 400.7 minted where each one landed, for CR
-- 701.17c's reader. The zone is not always a graveyard: a CR 614 replacement
-- can send a milled card elsewhere, and it was milled either way.
--
-- Not a read of the GameEvent.Moved entries the same mill appends: a card put
-- into a graveyard from a library WITHOUT the word "mill" was not milled (The
-- Master, Transcendent's ruling; CR 701.25a, CR 701.44a).
--
-- ONE entry per mill instruction per player, since they go all at once
-- (Contaminated Drink's ruling). Several players milling by one instruction
-- share a Parun.Types.EventGroup, which is what "one or more cards are milled"
-- reads (TriggerCondition.Mills).
data Milled = MkMilled
  { player :: PlayerId.PlayerId,
    cards :: Seq.Seq ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
