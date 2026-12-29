{-# LANGUAGE Safe #-}

module Parun.Types.FaceDownCharacteristics where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Ward as Ward

-- | CR 708.2: the characteristics LISTED by the ability or rules that allowed a
-- spell or permanent to be face down, carried on Facing's FaceDown arm.
--
-- COPIABLE, in layer 1b (CR 613.2b, 708.10), which is why this replaces the
-- printed face at Parun.Engine.Card.faceDownFace rather than being gathered as
-- a continuous effect over it.
--
-- ONLY the fields a printing lists. Everything CR 708.2a leaves off the list
-- (name, mana cost, colour, supertypes) is empty for every listing there is, so
-- it is Card.faceDownFace's constant rather than a field here.
--
-- Parametric in the quoted-ability type to break a module cycle, as
-- Parun.Types.GrantedAbility is; Parun.Types.Facing instantiates it.
data FaceDownCharacteristics ability = MkFaceDownCharacteristics
  { typeLine :: TypeLine.TypeLine,
    -- | Absent for a listing that names no creature -- Yedora's "Forest land"
    -- has no power to list, and CR 208.3 gives a noncreature permanent none.
    power :: Maybe Power.Power,
    toughness :: Maybe Toughness.Toughness,
    -- | CR 702.168b / 701.58a: the ward {2} disguise and cloak list. A Set where
    -- Parun.Types.Face.keywords counts: a listing says WHICH keywords the object
    -- has, and no rule lists one twice. Parun.Engine.Card.faceDownFace is where
    -- the two meet, at one instance each.
    keywords :: Set.Set Keyword.Keyword,
    -- | CR 708.2: whole quoted abilities the listing names, Magar of the Magic
    -- Strings' two.
    abilities :: [ability]
  }
  deriving (Eq, Ord, Show)

-- | CR 315.5b: "face-down conspiracy cards have no characteristics" -- no type,
-- no power or toughness, no ability.
noneValue :: FaceDownCharacteristics ability
noneValue =
  MkFaceDownCharacteristics
    { typeLine =
        TypeLine.MkTypeLine
          { TypeLine.supertypes = Set.empty,
            TypeLine.types = Set.empty,
            TypeLine.subtypes = []
          },
      power = Nothing,
      toughness = Nothing,
      keywords = Set.empty,
      abilities = []
    }

-- | CR 708.2a, which is the list for an ability or effect that names none: "it
-- becomes a 2\/2 face-down creature with no text, no name, no subtypes, and no
-- mana cost". Morph (CR 702.37c), manifest (CR 701.40a) and
-- Effect.TurnFaceDown's Backslide all list nothing and get this. An entry rider
-- that lists its own -- Yedora, Grave Gardener's "It's a Forest land" -- carries
-- a value of its own instead.
defaultValue :: FaceDownCharacteristics ability
defaultValue =
  MkFaceDownCharacteristics
    { typeLine =
        TypeLine.MkTypeLine
          { TypeLine.supertypes = Set.empty,
            TypeLine.types = Set.singleton CardType.Creature,
            TypeLine.subtypes = []
          },
      power = Just (Power.MkPower (Quantity.Literal 2)),
      toughness = Just (Toughness.MkToughness (Quantity.Literal 2)),
      keywords = Set.empty,
      abilities = []
    }

-- | CR 702.168b and CR 701.58a, disguise's and cloak's one listing: CR 708.2a's
-- plus ward {2}. The FaceDownReason on Parun.Types.Facing separates the two.
--
-- Ward {2} and not a family designator: Parun.Engine.Keyword.abilitiesFor needs
-- the WRITTEN instance to mint CR 702.21a's trigger with a cost on it.
disguisedValue :: FaceDownCharacteristics ability
disguisedValue =
  defaultValue
    { keywords =
        Set.singleton
          ( Keyword.Ward
              Ward.MkWard
                { Ward.cost =
                    NonEmpty.singleton
                      Cost.MkCost
                        { Cost.mana = Just (ManaCost.MkManaCost [ManaSymbol.Generic 2]),
                          Cost.components = []
                        },
                  Ward.perEach = Nothing
                }
          )
    }
