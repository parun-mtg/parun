{-# LANGUAGE Safe #-}

module Parun.Types.BearersTrigger where

import qualified Parun.Types.EntryTriggering as EntryTriggering
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.KeywordDesignator as KeywordDesignator

-- | A rule over the triggering of an object's triggered abilities, a
-- permanent's, a spell's or a dungeon's, whatever their event, read for the
-- player whose abilities they are (Parun.Types.PlayerEffect.BearersTrigger).
data BearersTrigger = MkBearersTrigger
  { -- | CR 113.7: whose abilities; CR 109.5's "you" is the bearer's controller or dungeon's owner.
    --
    -- A dungeon card (CR 309.2c) and a spell (CR 112.1) match too, so a row
    -- about permanents says IsInZone Battlefield (Parun.CardSpec's "no bearer
    -- filter reaches a dungeon card").
    bearers :: Filter.Filter Keyword.Keyword,
    -- | CR 702: which of them, by the keyword that minted them; Nothing for every one.
    abilities :: Maybe (KeywordDesignator.KeywordDesignator Keyword.Keyword),
    triggering :: EntryTriggering.EntryTriggering
  }
  deriving (Eq, Ord, Show)
