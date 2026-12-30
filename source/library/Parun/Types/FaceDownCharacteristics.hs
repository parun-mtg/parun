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

-- | CR 708.2: the characteristics listed by the ability or rules that allowed a
-- spell or permanent to be face down, carried on Facing's FaceDown arm.
--
-- Copiable, in layer 1b (CR 613.2b, 708.10), which is why this replaces the
-- printed face at Parun.Engine.Card.faceDownFace.
--
-- Only the fields a printing lists: everything CR 708.2a leaves off the list is
-- empty for every listing there is.
data FaceDownCharacteristics ability = MkFaceDownCharacteristics
  { typeLine :: TypeLine.TypeLine,
    -- | Nothing for a listing that names no creature (CR 208.3).
    power :: Maybe Power.Power,
    toughness :: Maybe Toughness.Toughness,
    -- | CR 702.168b / 701.58a: the keywords listed, each at one instance.
    keywords :: Set.Set Keyword.Keyword,
    -- | CR 708.2: whole quoted abilities the listing names.
    abilities :: [ability]
  }
  deriving (Eq, Ord, Show)

-- | CR 315.5b: a face-down conspiracy card has no characteristics.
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

-- | CR 708.2a: the list for an ability or effect that names none, a 2/2 creature.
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

-- | CR 702.168b and CR 701.58a, disguise's and cloak's one listing: CR 708.2a's plus ward {2}.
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
