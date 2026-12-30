{-# LANGUAGE Safe #-}

module Parun.Types.Milled where

import qualified Data.Sequence as Seq
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.17a: a player milled these cards, by the ids CR 400.7 minted where
-- each landed (CR 701.17c), which a CR 614 replacement can make a zone other
-- than the graveyard. One per instruction per player, several players' sharing
-- a Parun.Types.EventGroup.
--
-- Not a read of GameEvent.Moved: a card put into a graveyard from a library
-- without the word "mill" was not milled (CR 701.25a, CR 701.44a).
data Milled = MkMilled
  { player :: PlayerId.PlayerId,
    cards :: Seq.Seq ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
