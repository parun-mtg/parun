{-# LANGUAGE Safe #-}

module Parun.Types.BearersTrigger where

import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator

-- | A rule over the triggering of an object's triggered abilities, a
-- permanent's, a spell's (Echoes of Eternity) or a dungeon's (Hama Pashar, Ruin
-- Seeker), whatever their event, read for the player whose abilities they are
-- (Parun.Types.PlayerEffect.BearersTrigger).
data BearersTrigger = MkBearersTrigger
  { -- | CR 113.7: whose abilities it applies to, CR 109.5's "you" being the
    -- bearer's controller, or a dungeon card's owner. Neither a dungeon card
    -- (CR 309.2c) nor a spell (CR 112.1) is a permanent, so a row about
    -- permanents says IsInZone Battlefield (Parun.CardSpec's "CR 309.2c / 109.2
    -- no bearer filter reaches a dungeon card or a spell unless it names one").
    bearers :: Filter.Filter Keyword.Keyword,
    -- | CR 702: which of them, by the keyword that minted them (Nowhere to
    -- Run's "ward abilities"), or Nothing for every one (Sanctum of All).
    abilities :: Maybe (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    triggering :: EntryTriggering.EntryTriggering
  }
  deriving (Eq, Ord, Show)
