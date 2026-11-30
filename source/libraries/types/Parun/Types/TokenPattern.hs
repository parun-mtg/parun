{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.TokenPattern where

import qualified Data.Data as Data
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 111.1 / 614.1: which token creations a token replacement intercepts.
-- Doubling Season's token clause is Related You ("under your control") over any
-- token; Queen Allenal of Ruadach's narrows `whatToken` to creature tokens.
data TokenPattern = MkTokenPattern
  { whose :: ControllerRelation.ControllerRelation,
    -- | What the token being created IS, judged off the characteristics the
    -- creating effect gives it (CR 111.3). A creation of several lots matches
    -- when any lot does, and the row scales or swaps only the lots that do.
    whatToken :: Filter.Filter Keyword.Keyword,
    -- | CR 614.16: Doubling Season's "if an EFFECT would create", reaching only
    -- a lot TokenLot.byEffect marks. False for "if one or more tokens would be
    -- created", which reaches every lot.
    effectsOnly :: Bool,
    -- | CR 614.1a: "the first time you would create one or more tokens each
    -- turn" (Mirrormind Crown), spent by any creation of the player's this
    -- turn.
    firstEachTurn :: Bool
  }
  deriving (Data.Data, Eq, Ord, Show)
