{-# LANGUAGE Safe #-}

module Parun.Types.FromOutsideTheGame where

import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.OutsideDestination as OutsideDestination
import qualified Parun.Types.OutsidePick as OutsidePick

-- | CR 400.11c: which of the cards a player owns outside the game an
-- instruction may bring in, how many, where it puts what it brings, and whether
-- that instruction shows the cards first.
data FromOutsideTheGame = MkFromOutsideTheGame
  { -- | How many cards the instruction brings in.
    count :: Natural.Natural,
    -- | Whether the count is "up to"; without it the player brings in as many cards as it allows.
    upTo :: Bool,
    -- | Where the cards this instruction brings in arrive (CR 400.11b).
    destination :: OutsideDestination.OutsideDestination,
    -- | Which cards out there it admits (CR 400.11c), matched against the PRINTED FACE (CR 604.3).
    filter :: Filter.Filter Keyword.Keyword,
    -- | Whether CR 701.20a's reveal rides along.
    reveal :: Bool,
    -- | A characteristic no two of the cards may share (CR 201.2b); empty where none is stated.
    differentIn :: Set.Set DifferentIn.DifferentIn,
    -- | Who chooses which revealed cards come in, and how many; Nothing where every card does.
    pick :: Maybe OutsidePick.OutsidePick,
    -- | CR 400.11a: how many random cards of their sideboard the player looks at and chooses among; Nothing for every card outside the game.
    sample :: Maybe Natural.Natural,
    -- | CR 406.3: whether `OutsideDestination.Exile` is face down; read at no other destination.
    exiledFaceDown :: Bool
  }
  deriving (Eq, Ord, Show)
