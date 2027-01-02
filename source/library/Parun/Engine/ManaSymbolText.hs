{-# LANGUAGE Safe #-}

-- | CR 107.4: mana symbols as printed text, "{2}{W/U}" -- what a card's mana
-- cost is ingested from, and what CR 903.4 reads off its rules text -- and the
-- colours each symbol is (CR 202.2).
module Parun.Engine.ManaSymbolText where

import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Hybrid as Hybrid
import qualified Parun.Types.HybridPhyrexian as HybridPhyrexian
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaSymbolKind as ManaSymbolKind
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.ManaUnit as ManaUnit
import qualified Parun.Types.SourceQuality as SourceQuality
import qualified Text.Read as Read

-- | CR 107.4.
manaType :: Char -> Maybe ManaType.ManaType
manaType c = case c of
  'W' -> Just (ManaType.Colored Color.White)
  'U' -> Just (ManaType.Colored Color.Blue)
  'B' -> Just (ManaType.Colored Color.Black)
  'R' -> Just (ManaType.Colored Color.Red)
  'G' -> Just (ManaType.Colored Color.Green)
  'C' -> Just ManaType.Colorless
  _ -> Nothing

-- | The mana symbol inside one pair of braces, "W/U" for {W/U} (CR 107.4), or
-- Nothing for a symbol that is not a mana symbol ({T}, CR 107.5).
symbol :: Text.Text -> Maybe ManaSymbol.ManaSymbol
symbol s = case Text.unpack s of
  "X" -> Just ManaSymbol.Variable
  "S" -> Just (ManaSymbol.FromSource SourceQuality.Snow)
  "L" -> Just (ManaSymbol.FromSource SourceQuality.Legendary)
  "Z" -> Just (ManaSymbol.FromSource SourceQuality.Rainbow)
  [c] | Just m <- manaType c -> Just (ManaSymbol.OfType m)
  [c, '/', 'P'] | Just m <- manaType c -> Just (ManaSymbol.Phyrexian m)
  [a, '/', b, '/', 'P'] | Just (ManaType.Colored l) <- manaType a, Just (ManaType.Colored r) <- manaType b -> Just (ManaSymbol.HybridPhyrexian HybridPhyrexian.MkHybridPhyrexian {HybridPhyrexian.left = l, HybridPhyrexian.right = r})
  ['2', '/', c] | Just m <- manaType c -> Just (ManaSymbol.MonocoloredHybrid m)
  [a, '/', b] | Just l <- manaType a, Just r <- manaType b -> Just (ManaSymbol.Hybrid Hybrid.MkHybrid {Hybrid.left = l, Hybrid.right = r})
  digits | not (Foldable.null digits), Foldable.all Char.isDigit digits -> fmap ManaSymbol.Generic (Read.readMaybe digits)
  _ -> Nothing

-- | CR 903.4 / 903.4c: the mana symbols in rules text outside its reminder
-- text, which is parenthesized (CR 207.2a).
rulesTextSymbols :: Text.Text -> [ManaSymbol.ManaSymbol]
rulesTextSymbols =
  let go s = case s of
        [] -> []
        '(' : rest -> go (drop 1 (dropWhile (/= ')') rest))
        c : rest -> c : go rest
   in textSymbols . Text.pack . go . Text.unpack

-- | CR 107.4: every mana symbol in a text box, its reminder text's included.
textSymbols :: Text.Text -> [ManaSymbol.ManaSymbol]
textSymbols =
  let go s = case s of
        [] -> []
        '{' : rest ->
          let (inside, after) = break (== '}') rest
           in foldMap pure (symbol (Text.pack inside)) <> go (drop 1 after)
        _ : rest -> go rest
   in go . Text.unpack

-- CR 107.4a / 107.4e / 107.4f: each symbol counted once whatever else it is.
symbolsOfColor :: Color.Color -> [ManaSymbol.ManaSymbol] -> Int
symbolsOfColor color = Foldable.length . filter (Foldable.elem color . symbolColors)

-- CR 107.3 / 107.4a / 107.4c / 107.4e / 107.4f / 107.4g. A coloured kind is symbolColors', so a
-- hybrid or Phyrexian symbol of that colour is one (CR 107.4e / 107.4f). {H} is
-- {C/P} too (docs/decisions/whether-h-means-the-colorless-phyrexian-symbol.md).
isOfKind :: ManaSymbolKind.ManaSymbolKind -> ManaSymbol.ManaSymbol -> Bool
isOfKind kind manaSymbol = case (kind, manaSymbol) of
  (ManaSymbolKind.VariableSymbol, ManaSymbol.Variable) -> True
  (ManaSymbolKind.PlainSymbol wanted, ManaSymbol.OfType printed) -> wanted == printed
  (ManaSymbolKind.PhyrexianSymbol, ManaSymbol.Phyrexian _) -> True
  (ManaSymbolKind.PhyrexianSymbol, ManaSymbol.HybridPhyrexian _) -> True
  (ManaSymbolKind.ColoredSymbol color, _) -> maybe (not . Foldable.null) Foldable.elem color (symbolColors manaSymbol)
  (ManaSymbolKind.HybridSymbol, _) -> isHybrid manaSymbol
  _ -> False

-- CR 107.4e / 107.4f: a symbol of two halves, a hybrid Phyrexian one included
-- ("devotion to hybrid", Blended Twistling).
isHybrid :: ManaSymbol.ManaSymbol -> Bool
isHybrid manaSymbol = case manaSymbol of
  ManaSymbol.Hybrid _ -> True
  ManaSymbol.MonocoloredHybrid _ -> True
  ManaSymbol.HybridPhyrexian {} -> True
  _ -> False

-- CR 202.2b: only a coloured mana symbol carries a colour; colourless is not a
-- colour (CR 105.2c). A list, since a hybrid is all of its colours (CR 107.4e).
--
-- Here rather than beside Parun.Engine.Quantity's symbolValue because
-- Parun.Engine.Commander reads it, and Parun.Engine.Quantity reads that.
symbolColors :: ManaSymbol.ManaSymbol -> [Color.Color]
symbolColors manaSymbol = case manaSymbol of
  ManaSymbol.OfType (ManaType.Colored c) -> [c]
  ManaSymbol.OfType ManaType.Colorless -> []
  ManaSymbol.Hybrid (Hybrid.MkHybrid a b) -> Maybe.mapMaybe colorOfManaType [a, b]
  -- CR 107.4b/107.4e: a monocolored hybrid's other half is generic.
  ManaSymbol.MonocoloredHybrid t -> Maybe.maybeToList (colorOfManaType t)
  -- CR 107.4f / 202.2d, {C/P} having no colour.
  ManaSymbol.Phyrexian t -> Maybe.maybeToList (colorOfManaType t)
  -- CR 107.4f / 202.2d: both colours, whichever way was paid.
  ManaSymbol.HybridPhyrexian (HybridPhyrexian.MkHybridPhyrexian l r) -> [l, r]
  -- CR 107.4h: snow is neither a colour nor a type of mana, nor are its kin.
  ManaSymbol.FromSource _ -> []
  ManaSymbol.Generic _ -> []
  -- CR 107.3 / 202.2b: {X} contributes nothing to CR 700.5's devotion whatever
  -- was announced for it.
  ManaSymbol.Variable -> []
  -- Generic mana, however confined (CR 601.2h).
  ManaSymbol.ConfinedX _ -> []
  -- Never on a printed cost.
  ManaSymbol.Endless _ -> []

-- CR 105.2c.
colorOfManaType :: ManaType.ManaType -> Maybe Color.Color
colorOfManaType t = case t of
  ManaType.Colored c -> Just c
  ManaType.Colorless -> Nothing

-- CR 106.1a, 106.1b.
colorsOf :: Mana.Mana -> Set.Set Color.Color
colorsOf = Set.fromList . Maybe.mapMaybe (colorOfManaType . ManaUnit.manaType) . Mana.unwrap
