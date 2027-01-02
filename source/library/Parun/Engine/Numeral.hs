{-# LANGUAGE Safe #-}

-- | The numerals, digits 0 to 9, a card's printed parts hold (Baron Von
-- Count's rulings: 12 holds a 1 and a 2, and a number word holds none).
module Parun.Engine.Numeral where

import qualified Data.Char as Char
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Int as Int
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Power as Power
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Toughness as Toughness

inString :: String -> Set.Set Natural.Natural
inString = Set.fromList . fmap (Int.toNaturalSaturating . Char.digitToInt) . filter Char.isDigit

inText :: Text.Text -> Set.Set Natural.Natural
inText = inString . Text.unpack

inInteger :: Integer -> Set.Set Natural.Natural
inInteger = inString . show

-- | CR 107.4: a generic symbol prints its number, and a monocolored hybrid a 2.
-- A cost of no symbols is {0} (CR 118.5a).
inCost :: ManaCost.ManaCost -> Set.Set Natural.Natural
inCost (ManaCost.MkManaCost symbols) =
  let inSymbol symbol = case symbol of
        ManaSymbol.Generic n -> inInteger (toInteger n)
        ManaSymbol.MonocoloredHybrid _ -> Set.singleton 2
        _ -> Set.empty
   in case symbols of
        [] -> Set.singleton 0
        _ -> foldMap inSymbol symbols

-- | CR 208.1 / 208.2: the numbers written in a printed box, a star holding none
-- (docs/decisions/which-numerals-a-spell-has-for-baron-von-count.md).
inBox :: Quantity.Quantity -> Set.Set Natural.Natural
inBox quantity = case quantity of
  Quantity.Literal n -> inInteger n
  Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus left right)) -> inBox left <> inBox right
  _ -> Set.empty

-- | A face's power and toughness boxes.
inBoxes :: Face.Face card -> Set.Set Natural.Natural
inBoxes face = foldMap (inBox . Power.unwrap) (Face.power face) <> foldMap (inBox . Toughness.unwrap) (Face.toughness face)

-- | An object's mana cost, text box, power and toughness.
shown :: PC.ProjectedCharacteristics -> Set.Set Natural.Natural
shown pc = foldMap inCost (PC.manaCost pc) <> PC.textNumerals pc <> PC.boxNumerals pc
