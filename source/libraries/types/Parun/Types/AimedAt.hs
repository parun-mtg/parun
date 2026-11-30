{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.AimedAt where

import qualified Data.Data as Data
import Data.Set (Set)
import qualified Parun.Types.AimedPlayers as AimedPlayers
import qualified Parun.Types.AttackTargetKind as AttackTargetKind
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 508.1c through CR 802.3a: what a resolution-generated attack restriction
-- says the attack may not be AIMED at -- whose side of the board, and which of
-- CR 506.3's attackable things on that side. Chronomantic Escape's "creatures
-- can't attack you".
--
-- Parun.Types.CantAttackPlayer's defenders and kinds, split out so the stored
-- carrier (Parun.Types.ActiveAttackProhibition) and the effect
-- (Parun.Types.ForbidAttack) hold the same fields. Parun.Types.AimedPlayers
-- rather than that type's PlayerScope, since a resolution can also name the
-- players a slot holds (Chaos Dragon).
data AimedAt = MkAimedAt
  { defenders :: AimedPlayers.AimedPlayers,
    -- | CR 506.3: which announcements aimed at a player in 'defenders' are
    -- barred. Chronomantic Escape writes OfPlayer alone.
    kinds :: Set AttackTargetKind.AttackTargetKind,
    -- | CR 508.1c: which attacked permanents of those kinds are barred, the
    -- player themselves never; Nothing bars every announcement 'kinds' names. Jace,
    -- Multiverse Architect's "Jaces you control". Parun.FilterPositionLintSpec's
    -- "CR 508.1c no card writes a permanents filter on a rule permission"
    -- keeps it off Parun.Types.RulePermission's waiver.
    permanents :: Maybe (Filter.Filter Keyword.Keyword)
  }
  deriving (Data.Data, Eq, Ord, Show)
