{-# LANGUAGE Safe #-}

module Parun.Codec.FromOutsideTheGame where

import qualified Control.Monad as Monad
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardSelection as CardSelection
import qualified Parun.Codec.DifferentIn as DifferentIn
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.OutsideDestination as OutsideDestination
import qualified Parun.Codec.OutsidePick as OutsidePick
import qualified Parun.Codec.SlotName as SlotName
import qualified Parun.Codec.Trait as Trait
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.CardSelection as CardSelection.Type
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame

-- | A bare object keyed by the record's field names.

-- Every key down to `reveal` is required: each is a clause of the
-- printed sentence that every producer STATES, so a default would let a card
-- file that omitted one print a sentence its card does not. For the
-- rest the absent key is the sentence that does not print the clause.
--
-- The keyword codec is a PARAMETER; see Parun.Codec.Filter's header.
codec :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (FromOutsideTheGame.FromOutsideTheGame keyword)
codec keywordCodec =
  Fields.objectWith (randomIsPrinted Monad.>=> sampleIsPrinted) $
    FromOutsideTheGame.MkFromOutsideTheGame
      <$> Fields.required "count" Common.natural FromOutsideTheGame.count
      <*> Fields.required "upTo" Common.boolean FromOutsideTheGame.upTo
      <*> Fields.required "destination" OutsideDestination.codec FromOutsideTheGame.destination
      <*> Fields.required "filter" (Filter.codec keywordCodec) FromOutsideTheGame.filter
      <*> Fields.required "reveal" Common.boolean FromOutsideTheGame.reveal
      <*> Fields.defaulted "differentIn" Set.empty (Common.set DifferentIn.codec) FromOutsideTheGame.differentIn
      <*> Fields.defaulted "pick" Nothing (Common.maybe OutsidePick.codec) FromOutsideTheGame.pick
      <*> Fields.optional "sample" Common.natural FromOutsideTheGame.sample
      <*> Fields.defaulted "exiledFaceDown" False Common.boolean FromOutsideTheGame.exiledFaceDown
      <*> Fields.defaulted "selection" CardSelection.Type.ByChoice CardSelection.codec FromOutsideTheGame.selection
      <*> Fields.optional "sharing" Trait.codec FromOutsideTheGame.sharing
      <*> Fields.defaulted "intoCommanderGames" False Common.boolean FromOutsideTheGame.intoCommanderGames
      <*> Fields.optional "slot" SlotName.codec FromOutsideTheGame.slot

-- | `codec` refusing a slot, for a cost's payload and a draw rewrite's:
-- Parun.Types.FromOutsideTheGame.slot's Unprinted paragraph.
slotless :: (Typeable.Typeable keyword, Eq keyword) => Codec.Codec keyword -> Codec.Codec (FromOutsideTheGame.FromOutsideTheGame keyword)
slotless keywordCodec =
  let refuse payload
        | Maybe.isJust (FromOutsideTheGame.slot payload) = Left (Text.pack "FromOutsideTheGame: a slot in a cost or a draw rewrite is unprinted and not supported")
        | otherwise = Right payload
   in (codec keywordCodec) {Codec.decode = Codec.decode (codec keywordCodec) Monad.>=> refuse}

-- | Parun.Types.FromOutsideTheGame.selection's Unprinted paragraph.
randomIsPrinted :: FromOutsideTheGame.FromOutsideTheGame keyword -> Either Text.Text (FromOutsideTheGame.FromOutsideTheGame keyword)
randomIsPrinted payload
  | FromOutsideTheGame.selection payload == CardSelection.Type.AtRandom
      && (FromOutsideTheGame.upTo payload || not (Set.null (FromOutsideTheGame.differentIn payload)) || Maybe.isJust (FromOutsideTheGame.pick payload) || Maybe.isJust (FromOutsideTheGame.sample payload) || Maybe.isJust (FromOutsideTheGame.sharing payload)) =
      Left (Text.pack "FromOutsideTheGame: a random selection beside upTo, differentIn, pick, sample or sharing is unprinted and not supported")
  | otherwise = Right payload

-- | Parun.Types.FromOutsideTheGame.intoCommanderGames's Unprinted paragraph.
sampleIsPrinted :: FromOutsideTheGame.FromOutsideTheGame keyword -> Either Text.Text (FromOutsideTheGame.FromOutsideTheGame keyword)
sampleIsPrinted payload
  | FromOutsideTheGame.intoCommanderGames payload && Maybe.isJust (FromOutsideTheGame.sample payload) =
      Left (Text.pack "FromOutsideTheGame: intoCommanderGames beside sample is unprinted and not supported")
  | otherwise = Right payload
