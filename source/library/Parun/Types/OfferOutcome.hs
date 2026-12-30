{-# LANGUAGE Safe #-}

module Parun.Types.OfferOutcome where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Facing as Facing
import qualified Parun.Types.ObjectId as ObjectId

-- | CR 608.2g: what came of offering a player one cast or play during a resolution.
data OfferOutcome
  = -- | Nothing could be taken, or the player declined.
    Declined
  | -- | CR 305.2a: this card was played as a land.
    Played ObjectId.ObjectId
  | -- | CR 601.2i: this card was cast, and became this spell.
    Cast ObjectId.ObjectId ObjectId.ObjectId
  | -- | CR 601.2 / 734.1: a cast reversed; True where a forced one's last asking could offer less.
    Reversed ObjectId.ObjectId CardName.CardName Facing.Facing Bool
  deriving (Eq, Ord, Show)
