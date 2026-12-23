{-# LANGUAGE Safe #-}

module Parun.Codec.SubtypeSpec where

import qualified GHC.Stack as Stack
import qualified Parun.Codec.Subtype as Subtype
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.Spec as Spec
import qualified Parun.Types.Subtype as Subtype

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Codec.Subtype" $ do
  Spec.it s "Mountain" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Mountain
      " \"Mountain\" "
  Spec.it s "Swamp" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Swamp
      " \"Swamp\" "
  Spec.it s "Forest" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Forest
      " \"Forest\" "
  Spec.it s "Island" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Island
      " \"Island\" "
  Spec.it s "Plains" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Plains
      " \"Plains\" "
  Spec.it s "Goblin" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Goblin
      " \"Goblin\" "
  Spec.it s "Warrior" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Warrior
      " \"Warrior\" "
  Spec.it s "Human" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Human
      " \"Human\" "
  Spec.it s "Bird" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Bird
      " \"Bird\" "
  Spec.it s "Ogre" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Ogre
      " \"Ogre\" "
  Spec.it s "Centaur" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Centaur
      " \"Centaur\" "
  Spec.it s "Cat" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Cat
      " \"Cat\" "
  Spec.it s "Dinosaur" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Dinosaur
      " \"Dinosaur\" "
  Spec.it s "Beast" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Beast
      " \"Beast\" "
  Spec.it s "Rat" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Rat
      " \"Rat\" "
  Spec.it s "Elephant" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Elephant
      " \"Elephant\" "
  Spec.it s "Myr" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Myr
      " \"Myr\" "
  Spec.it s "Skeleton" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Skeleton
      " \"Skeleton\" "
  Spec.it s "Wall" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Wall
      " \"Wall\" "
  Spec.it s "Wizard" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Wizard
      " \"Wizard\" "
  Spec.it s "Shapeshifter" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Shapeshifter
      " \"Shapeshifter\" "
  Spec.it s "Lhurgoyf" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Lhurgoyf
      " \"Lhurgoyf\" "
  Spec.it s "Arcane" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Arcane
      " \"Arcane\" "
  Spec.it s "Barbarian" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Barbarian
      " \"Barbarian\" "
  Spec.it s "Zombie" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Zombie
      " \"Zombie\" "
  Spec.it s "Fungus" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Fungus
      " \"Fungus\" "
  Spec.it s "Elemental" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Elemental
      " \"Elemental\" "
  Spec.it s "Rogue" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Rogue
      " \"Rogue\" "
  Spec.it s "Hag" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Hag
      " \"Hag\" "
  Spec.it s "Warlock" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Warlock
      " \"Warlock\" "
  Spec.it s "Soldier" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Soldier
      " \"Soldier\" "
  Spec.it s "Phyrexian" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Phyrexian
      " \"Phyrexian\" "
  Spec.it s "Elf" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Elf
      " \"Elf\" "
  Spec.it s "Nightmare" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Nightmare
      " \"Nightmare\" "
  Spec.it s "Horse" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Horse
      " \"Horse\" "
  Spec.it s "Aura" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Aura
      " \"Aura\" "
  Spec.it s "Equipment" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Equipment
      " \"Equipment\" "
  Spec.it s "Scout" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Scout
      " \"Scout\" "
  Spec.it s "Artificer" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Artificer
      " \"Artificer\" "
  Spec.it s "Troll" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Troll
      " \"Troll\" "
  Spec.it s "Nomad" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Nomad
      " \"Nomad\" "
  Spec.it s "Shaman" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Shaman
      " \"Shaman\" "
  Spec.it s "Demon" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Demon
      " \"Demon\" "
  Spec.it s "Cleric" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Cleric
      " \"Cleric\" "
  Spec.it s "Illusion" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Illusion
      " \"Illusion\" "
  Spec.it s "Spirit" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Spirit
      " \"Spirit\" "
  Spec.it s "Angel" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Angel
      " \"Angel\" "
  Spec.it s "Insect" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Insect
      " \"Insect\" "
  Spec.it s "Berserker" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Berserker
      " \"Berserker\" "
  Spec.it s "Thopter" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Thopter
      " \"Thopter\" "
  Spec.it s "Dragon" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Dragon
      " \"Dragon\" "
  Spec.it s "Unicorn" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Unicorn
      " \"Unicorn\" "
  Spec.it s "Curse" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Curse
      " \"Curse\" "
  Spec.it s "Desert" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Desert
      " \"Desert\" "
  Spec.it s "Faerie" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Faerie
      " \"Faerie\" "
  Spec.it s "Rhino" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Rhino
      " \"Rhino\" "
  Spec.it s "Jace" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Jace
      " \"Jace\" "
  Spec.it s "Wraith" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Wraith
      " \"Wraith\" "
  Spec.it s "Golem" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Golem
      " \"Golem\" "
  Spec.it s "Turtle" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Turtle
      " \"Turtle\" "
  Spec.it s "Mongoose" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Mongoose
      " \"Mongoose\" "
  Spec.it s "Frog" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Frog
      " \"Frog\" "
  Spec.it s "Vampire" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Vampire
      " \"Vampire\" "
  Spec.it s "Dryad" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Dryad
      " \"Dryad\" "
  Spec.it s "Knight" $
    CommonSpec.assertCodec
      s
      Subtype.codec
      Subtype.Knight
      " \"Knight\" "
  -- Exhaustive where the literals above are representative: Arm.enum derives
  -- the arm list from the type, so this is what would catch a constructor the
  -- derivation missed or two that encode alike.
  Spec.it s "round trips every constructor" $ CommonSpec.assertEnumCodec s Subtype.codec
  Spec.it s "has a schema" $
    CommonSpec.assertHasSchema s Subtype.codec
