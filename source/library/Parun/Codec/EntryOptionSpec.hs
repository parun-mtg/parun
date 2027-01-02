{-# LANGUAGE Safe #-}

module Parun.Codec.EntryOptionSpec where

import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.EntryOption as EntryOption
import qualified Parun.Codec.GrantedAbility as GrantedAbility
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.EntryOption as EntryOption
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.Subtype as Subtype

-- CR 208.2b / 614.1c: one of the shapes an as-enters choice offers. EntryOption
-- has one constructor, so both shapes ride one case -- a plain option and one
-- carrying a nonempty keyword set.
spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.EntryOption" $ do
  Spec.it s "MkEntryOption round-trips with an empty keyword set" $
    CommonSpec.assertCodec
      s
      (EntryOption.codec (GrantedAbility.codec Card.codec))
      (EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 3 3), EntryOption.keywords = Set.empty, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty})
      " {\"size\":{\"power\":3,\"toughness\":3}} "
  Spec.it s "MkEntryOption round-trips with its keyword set" $
    CommonSpec.assertCodec
      s
      (EntryOption.codec (GrantedAbility.codec Card.codec))
      (EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 1 6), EntryOption.keywords = Set.singleton Keyword.Defender, EntryOption.abilities = [], EntryOption.subtypes = Set.empty, EntryOption.cardTypes = Set.empty})
      " {\"size\":{\"power\":1,\"toughness\":6},\"keywords\":[{\"type\":\"Defender\"}]} "
  -- Primal Clay's "1/6 Wall artifact creature with defender".
  Spec.it s "MkEntryOption round-trips with its subtype set" $
    CommonSpec.assertCodec
      s
      (EntryOption.codec (GrantedAbility.codec Card.codec))
      (EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 1 6), EntryOption.keywords = Set.singleton Keyword.Defender, EntryOption.abilities = [], EntryOption.subtypes = Set.singleton (Subtype.Listed ListedSubtype.Wall), EntryOption.cardTypes = Set.empty})
      " {\"size\":{\"power\":1,\"toughness\":6},\"keywords\":[{\"type\":\"Defender\"}],\"subtypes\":[\"Wall\"]} "
  -- Displaced Dinosaurs' "7/7 Dinosaur creature in addition to its other types".
  Spec.it s "MkEntryOption round-trips with its card type set" $
    CommonSpec.assertCodec
      s
      (EntryOption.codec (GrantedAbility.codec Card.codec))
      (EntryOption.MkEntryOption {EntryOption.size = Just (SetPowerToughness.MkSetPowerToughness 7 7), EntryOption.keywords = Set.empty, EntryOption.abilities = [], EntryOption.subtypes = Set.singleton (Subtype.Listed ListedSubtype.Dinosaur), EntryOption.cardTypes = Set.singleton CardType.Creature})
      " {\"size\":{\"power\":7,\"toughness\":7},\"subtypes\":[\"Dinosaur\"],\"cardTypes\":[\"Creature\"]} "
