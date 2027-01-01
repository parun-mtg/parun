{-# LANGUAGE Safe #-}

module Parun.Codec.TypeLineSpec where

import qualified Data.Either as Either
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.TypeLine as TypeLine
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TypeLine as TypeLine

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.TypeLine" $ do
  Spec.it s "MkTypeLine" $
    CommonSpec.assertCodec
      s
      TypeLine.codec
      (TypeLine.MkTypeLine (Set.singleton (Supertype.Listed ListedSupertype.Basic)) (Set.singleton CardType.Land) [Subtype.Listed ListedSubtype.Mountain])
      " {\"supertypes\":[\"Basic\"],\"types\":[\"Land\"],\"subtypes\":[\"Mountain\"]} "
  -- CR 308.1/308.2: the kindred shape -- two card types, and a CREATURE subtype
  -- on a card that is not a creature.
  Spec.it s "MkTypeLine (kindred)" $
    CommonSpec.assertCodec
      s
      TypeLine.codec
      (TypeLine.MkTypeLine Set.empty (Set.fromList [CardType.Kindred, CardType.Enchantment]) [Subtype.Listed ListedSubtype.Faerie])
      " {\"types\":[\"Enchantment\",\"Kindred\"],\"subtypes\":[\"Faerie\"]} "
  -- CR 306.3 / 205.3j: a type line whose subtype is a planeswalker type.
  Spec.it s "MkTypeLine (planeswalker)" $
    CommonSpec.assertCodec
      s
      TypeLine.codec
      (TypeLine.MkTypeLine (Set.singleton (Supertype.Listed ListedSupertype.Legendary)) (Set.singleton CardType.Planeswalker) [Subtype.Listed ListedSubtype.Jace])
      " {\"supertypes\":[\"Legendary\"],\"types\":[\"Planeswalker\"],\"subtypes\":[\"Jace\"]} "
  -- CR 205.3a: subtypes keep their printed order, Llanowar Elves's Elf Druid.
  Spec.it s "MkTypeLine (printed order)" $
    CommonSpec.assertCodec
      s
      TypeLine.codec
      (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Creature) [Subtype.Listed ListedSubtype.Elf, Subtype.Listed ListedSubtype.Druid])
      " {\"types\":[\"Creature\"],\"subtypes\":[\"Elf\",\"Druid\"]} "
  Spec.it s "rejects a repeated subtype" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"types\":[\"Creature\"],\"subtypes\":[\"Elf\",\"Elf\"]} ") >>= Codec.decode TypeLine.codec))
      "expected a decode failure"
  -- The typeLine requirement only guards a truncated file if it reaches the
  -- content, and an empty types set is the shape a half-written file takes.
  Spec.it s "rejects an empty types set" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {\"types\":[]} ") >>= Codec.decode TypeLine.codec))
      "expected a decode failure"
  Spec.it s "rejects an absent types key" $
    Spec.assertBool
      s
      (Either.isLeft (Common.parse (Text.pack " {} ") >>= Codec.decode TypeLine.codec))
      "expected a decode failure"
  Spec.it s "omits empty supertypes and subtypes" $
    CommonSpec.assertCodec
      s
      TypeLine.codec
      (TypeLine.MkTypeLine Set.empty (Set.singleton CardType.Sorcery) [])
      " {\"types\":[\"Sorcery\"]} "
