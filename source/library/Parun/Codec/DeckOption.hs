{-# LANGUAGE Safe #-}

module Parun.Codec.DeckOption where

import qualified Data.Map.Strict as Map
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ActivatedAbility as ActivatedAbility
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DeckOption as DeckOption

codec :: (Typeable.Typeable card, Eq card) => Codec.Codec card -> Codec.Codec (DeckOption.DeckOption card)
codec cardCodec =
  Fields.object $
    DeckOption.MkDeckOption
      <$> Fields.required "name" Common.text DeckOption.name
      <*> Fields.defaulted "points" 0 Common.natural DeckOption.points
      <*> Fields.defaulted "genericMana" 0 Common.natural DeckOption.genericMana
      <*> Fields.defaulted "power" 0 Common.natural DeckOption.power
      <*> Fields.defaulted "toughness" 0 Common.natural DeckOption.toughness
      <*> Fields.defaulted "keywords" Map.empty (Common.repeats Keyword.codec) DeckOption.keywords
      <*> Fields.defaulted "activatedAbilities" [] (Common.list (ActivatedAbility.codec cardCodec (GrantedAbility.codec cardCodec))) DeckOption.activatedAbilities
      <*> Fields.defaulted "triggeredAbilities" [] (Common.list (TriggeredAbility.codec cardCodec (GrantedAbility.codec cardCodec))) DeckOption.triggeredAbilities
