{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypeSpec where

import qualified Data.List as List
import qualified Data.Set as Set
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.UnlistedSubtype as UnlistedSubtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Subtype" $ do
  Spec.it s "Mountain" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Mountain)
      " \"Mountain\" "
  Spec.it s "Swamp" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Swamp)
      " \"Swamp\" "
  Spec.it s "Forest" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Forest)
      " \"Forest\" "
  Spec.it s "Island" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Island)
      " \"Island\" "
  Spec.it s "Plains" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Plains)
      " \"Plains\" "
  Spec.it s "Goblin" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Goblin)
      " \"Goblin\" "
  Spec.it s "Warrior" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Warrior)
      " \"Warrior\" "
  Spec.it s "Human" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Human)
      " \"Human\" "
  Spec.it s "Bird" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Bird)
      " \"Bird\" "
  Spec.it s "Ogre" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Ogre)
      " \"Ogre\" "
  Spec.it s "Centaur" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Centaur)
      " \"Centaur\" "
  Spec.it s "Cat" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Cat)
      " \"Cat\" "
  Spec.it s "Dinosaur" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Dinosaur)
      " \"Dinosaur\" "
  Spec.it s "Beast" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Beast)
      " \"Beast\" "
  Spec.it s "Rat" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Rat)
      " \"Rat\" "
  Spec.it s "Elephant" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Elephant)
      " \"Elephant\" "
  Spec.it s "Myr" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Myr)
      " \"Myr\" "
  Spec.it s "Skeleton" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Skeleton)
      " \"Skeleton\" "
  Spec.it s "Wall" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Wall)
      " \"Wall\" "
  Spec.it s "Wizard" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Wizard)
      " \"Wizard\" "
  Spec.it s "Shapeshifter" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Shapeshifter)
      " \"Shapeshifter\" "
  Spec.it s "Lhurgoyf" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Lhurgoyf)
      " \"Lhurgoyf\" "
  Spec.it s "Arcane" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Arcane)
      " \"Arcane\" "
  Spec.it s "Barbarian" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Barbarian)
      " \"Barbarian\" "
  Spec.it s "Zombie" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Zombie)
      " \"Zombie\" "
  Spec.it s "Fungus" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Fungus)
      " \"Fungus\" "
  Spec.it s "Elemental" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Elemental)
      " \"Elemental\" "
  Spec.it s "Rogue" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Rogue)
      " \"Rogue\" "
  Spec.it s "Hag" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Hag)
      " \"Hag\" "
  Spec.it s "Warlock" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Warlock)
      " \"Warlock\" "
  Spec.it s "Soldier" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Soldier)
      " \"Soldier\" "
  Spec.it s "Phyrexian" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Phyrexian)
      " \"Phyrexian\" "
  Spec.it s "Elf" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Elf)
      " \"Elf\" "
  Spec.it s "Nightmare" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Nightmare)
      " \"Nightmare\" "
  Spec.it s "Horse" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Horse)
      " \"Horse\" "
  Spec.it s "Aura" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Aura)
      " \"Aura\" "
  Spec.it s "Equipment" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Equipment)
      " \"Equipment\" "
  Spec.it s "Scout" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Scout)
      " \"Scout\" "
  Spec.it s "Artificer" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Artificer)
      " \"Artificer\" "
  Spec.it s "Troll" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Troll)
      " \"Troll\" "
  Spec.it s "Nomad" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Nomad)
      " \"Nomad\" "
  Spec.it s "Shaman" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Shaman)
      " \"Shaman\" "
  Spec.it s "Demon" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Demon)
      " \"Demon\" "
  Spec.it s "Cleric" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Cleric)
      " \"Cleric\" "
  Spec.it s "Illusion" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Illusion)
      " \"Illusion\" "
  Spec.it s "Spirit" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Spirit)
      " \"Spirit\" "
  Spec.it s "Angel" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Angel)
      " \"Angel\" "
  Spec.it s "Insect" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Insect)
      " \"Insect\" "
  Spec.it s "Berserker" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Berserker)
      " \"Berserker\" "
  Spec.it s "Thopter" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Thopter)
      " \"Thopter\" "
  Spec.it s "Dragon" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Dragon)
      " \"Dragon\" "
  Spec.it s "Unicorn" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Unicorn)
      " \"Unicorn\" "
  Spec.it s "Curse" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Curse)
      " \"Curse\" "
  Spec.it s "Desert" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Desert)
      " \"Desert\" "
  Spec.it s "Faerie" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Faerie)
      " \"Faerie\" "
  Spec.it s "Rhino" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Rhino)
      " \"Rhino\" "
  Spec.it s "Jace" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Jace)
      " \"Jace\" "
  Spec.it s "Wraith" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Wraith)
      " \"Wraith\" "
  Spec.it s "Golem" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Golem)
      " \"Golem\" "
  Spec.it s "Turtle" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Turtle)
      " \"Turtle\" "
  Spec.it s "Mongoose" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Mongoose)
      " \"Mongoose\" "
  Spec.it s "Frog" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Frog)
      " \"Frog\" "
  Spec.it s "Vampire" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Vampire)
      " \"Vampire\" "
  Spec.it s "Dryad" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Dryad)
      " \"Dryad\" "
  Spec.it s "Knight" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Listed ListedSubtype.Knight)
      " \"Knight\" "
  Spec.it s "Chicken" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      (Subtype.Unlisted UnlistedSubtype.Chicken)
      " \"Chicken\" "
  -- The wire writes a listed name and an unlisted one alike.
  Spec.it s "no name is in both enums" $ do
    let names = fmap Subtype.name Subtype.every
    Spec.assertEqWith s "repeated names" (names List.\\ Set.toList (Set.fromList names)) []
