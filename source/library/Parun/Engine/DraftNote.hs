{-# LANGUAGE Safe #-}

-- | CR 905.2b: what a player notes of a card during a draft.
module Parun.Engine.DraftNote where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Parun.Engine.Card as Card.Engine
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.DraftNote as DraftNote
import qualified Parun.Types.Face as Face
import qualified Parun.Types.TypeLine as TypeLine

-- | The note of a card removed from the draft face up (Animus of Predation),
-- by its characteristics off the stack.
removed :: Card.Card -> DraftNote.DraftNote
removed card =
  let face = Card.Engine.combined card
      creature = Set.member CardType.Creature (TypeLine.types (Face.typeLine face))
   in DraftNote.Removed (Face.name face) (if creature then Map.keysSet (Face.keywords face) else Set.empty)
