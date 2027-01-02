{-# LANGUAGE Safe #-}

module Parun.Codec.FromOutsideTheGame where

import qualified Data.Set as Set
import qualified Parun.Codec.DifferentIn as DifferentIn
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.OutsideDestination as OutsideDestination
import qualified Parun.Codec.OutsidePick as OutsidePick
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.FromOutsideTheGame as FromOutsideTheGame

-- | A bare object keyed by the record's field names.

-- Every key down to `reveal` is required: each is a clause of the
-- printed sentence that every producer STATES, so a default would let a card
-- file that omitted one print a sentence its card does not. For the
-- rest the absent key is the sentence that does not print the clause.
codec :: Codec.Codec FromOutsideTheGame.FromOutsideTheGame
codec =
  Fields.object $
    FromOutsideTheGame.MkFromOutsideTheGame
      <$> Fields.required "count" Common.natural FromOutsideTheGame.count
      <*> Fields.required "upTo" Common.boolean FromOutsideTheGame.upTo
      <*> Fields.required "destination" OutsideDestination.codec FromOutsideTheGame.destination
      <*> Fields.required "filter" (Filter.codec Keyword.codec) FromOutsideTheGame.filter
      <*> Fields.required "reveal" Common.boolean FromOutsideTheGame.reveal
      <*> Fields.defaulted "differentIn" Set.empty (Common.set DifferentIn.codec) FromOutsideTheGame.differentIn
      <*> Fields.defaulted "pick" Nothing (Common.maybe OutsidePick.codec) FromOutsideTheGame.pick
      <*> Fields.optional "sample" Common.natural FromOutsideTheGame.sample
      <*> Fields.defaulted "exiledFaceDown" False Common.boolean FromOutsideTheGame.exiledFaceDown
