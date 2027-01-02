{-# LANGUAGE Safe #-}

module Parun.Codec.DeckOption where

import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.ActivatedAbility as ActivatedAbility
import qualified Parun.Codec.Color as Color
import qualified Parun.Codec.Filter as Filter
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.ManaCost as ManaCost
import qualified Parun.Codec.PlayerStaticAbility as PlayerStaticAbility
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.Codec.TriggeredAbility as TriggeredAbility
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.DeckOption as DeckOption
import qualified Parun.Types.ManaCost as ManaCost.Type

codec :: (Typeable.Typeable card, Eq card) => Codec.Codec card -> Codec.Codec (DeckOption.DeckOption card)
codec cardCodec =
  Fields.object $
    DeckOption.MkDeckOption
      <$> Fields.required "name" Common.text DeckOption.name
      <*> Fields.defaulted "points" 0 Common.natural DeckOption.points
      <*> Fields.defaulted "mana" (ManaCost.Type.MkManaCost []) ManaCost.codec DeckOption.mana
      <*> Fields.defaulted "power" 0 Common.natural DeckOption.power
      <*> Fields.defaulted "toughness" 0 Common.natural DeckOption.toughness
      <*> Fields.defaulted "colorIndicator" Set.empty (Common.set Color.codec) DeckOption.colorIndicator
      <*> Fields.defaulted "identityColors" Set.empty (Common.set Color.codec) DeckOption.identityColors
      <*> Fields.defaulted "subtypes" Set.empty (Common.set Subtype.codec) DeckOption.subtypes
      <*> Fields.defaulted "keywords" Map.empty (Common.repeats Keyword.codec) DeckOption.keywords
      <*> Fields.defaulted "activatedAbilities" [] (Common.list (ActivatedAbility.codec cardCodec (GrantedAbility.codec cardCodec))) DeckOption.activatedAbilities
      <*> Fields.defaulted "playerAbilities" [] (Common.list PlayerStaticAbility.codec) DeckOption.playerAbilities
      <*> Fields.defaulted "triggeredAbilities" [] (Common.list (TriggeredAbility.codec cardCodec (GrantedAbility.codec cardCodec))) DeckOption.triggeredAbilities
      <*> Fields.defaulted "fills" [] (Common.list (Filter.codec Keyword.codec)) DeckOption.fills
      <*> Fields.defaulted "becomes" Nothing (Common.maybe cardCodec) DeckOption.becomes
