{-# LANGUAGE Safe #-}

module Parun.Codec.EntryOption where

import qualified Data.Set as Set
import qualified Data.Typeable as Typeable
import qualified Parun.Codec.CardType as CardType
import qualified Parun.Codec.Keyword as Keyword
import qualified Parun.Codec.SetPowerToughness as SetPowerToughness
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Types.EntryOption as EntryOption

-- | An option stating a size states both halves of it, a 0 among them, as
-- Parun.Codec.SetPowerToughness requires.
codec :: (Typeable.Typeable ability, Eq ability) => Codec.Codec ability -> Codec.Codec (EntryOption.EntryOption ability)
codec abilityCodec =
  Fields.object $
    EntryOption.MkEntryOption
      <$> Fields.optional "size" (SetPowerToughness.codec Common.integer) EntryOption.size
      <*> Fields.defaulted "keywords" Set.empty (Common.set Keyword.codec) EntryOption.keywords
      <*> Fields.defaulted "abilities" [] (Common.list abilityCodec) EntryOption.abilities
      <*> Fields.defaulted "subtypes" Set.empty (Common.set Subtype.codec) EntryOption.subtypes
      <*> Fields.defaulted "cardTypes" Set.empty (Common.set CardType.codec) EntryOption.cardTypes
