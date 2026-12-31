{-# LANGUAGE Safe #-}

module Parun.Types.DurationEvent where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlaneswalkedFrom as PlaneswalkedFrom
import qualified Parun.Types.RollTrigger as RollTrigger
import qualified Parun.Types.SlotName as SlotName

-- | CR 611.2a: the event a stated "until ..." duration ends at.
data DurationEvent
  = -- | CR 701.27b: the effect's source is turned face down (Vesuvan Shapeshifter).
    SourceTurnedFaceDown
  | -- | CR 601.2i: a player casts a spell this matches (Soul Sculptor).
    SpellCast (Filter.Filter Keyword.Keyword)
  | -- | CR 901.11: a player planeswalks, away from what the payload names (Agyrem, Chaotic Aether).
    Planeswalked PlaneswalkedFrom.PlaneswalkedFrom
  | -- | CR 607.2a: the effect's source exiled a card for the effect's controller (Furious Rise).
    SourceExiledCard
  | -- | CR 611.2a / 400.7: the source leaves the battlefield, not by phasing out (CR 702.26d).
    SourceLeftBattlefield
  | -- | CR 601.2i / 400.7: the card this slot bound is cast, as that very object.
    BoundCardCast SlotName.SlotName
  | -- | BoundCardCast with its slot baked by Parun.Engine.Expiry.arm; runtime-only.
    CardCast ObjectId.ObjectId
  | -- | CR 706.2: a die roll comes out so (Drop Tower).
    --
    -- Unprinted: a roll to visit, or a natural result.
    -- Parun.Codec.DurationEvent refuses both.
    DieRolled RollTrigger.RollTrigger
  deriving (Eq, Ord, Show)
