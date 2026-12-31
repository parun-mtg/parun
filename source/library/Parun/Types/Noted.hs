{-# LANGUAGE Safe #-}

module Parun.Types.Noted where

import qualified Data.Map as Map
import qualified Data.Sequence as Seq
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 607.1 / 607.2e: the information a linked ability recorded for an object.
data Noted
  = -- | NoteKind.ManaSpent's run of mana.
    NotedMana (Seq.Seq ManaType.ManaType)
  | -- | NoteKind.Number's number last noted for no player, beside those summed for each player.
    NotedNumbers (Maybe Integer) (Map.Map PlayerId.PlayerId Integer)
  deriving (Eq, Ord, Show)
