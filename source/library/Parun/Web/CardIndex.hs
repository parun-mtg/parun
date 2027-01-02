{-# LANGUAGE Safe #-}

-- | The card search of the deck builder and the Cards screen: a slim entry
-- per card, and the query that filters and orders them.
module Parun.Web.CardIndex where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Void as Void
import qualified Parun.DeckList as DeckList
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.Quantity as Quantity
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Play.CardColors as CardColors
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Face as Face
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.SideDeck as SideDeck
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Web.Card as Web.Card
import qualified Parun.Web.Html as Html

-- | A card as it is searched and shown.
data Entry = MkEntry
  { name :: CardName.CardName,
    -- | Its faces, in printed order.
    faces :: [Printed],
    -- | Its cost as its faces combine (CR 709.4b), or else its first face's.
    cost :: Maybe ManaCost.ManaCost,
    -- | Its mana value, likewise (CR 202.3, 709.4b).
    value :: Integer,
    colours :: Set.Set Color.Color,
    -- | Every face's card types.
    types :: Set.Set CardType.CardType,
    -- | Every face's name, type line and rules text, case-folded, to match.
    folded :: Text.Text,
    -- | Whether the card is a basic land, which every card pool admits
    -- (CR 100.2b, 205.4c).
    basic :: Bool,
    -- | The choices the card makes as its deck is built, in each section of
    -- a list that reads one (Parun.DeckList.offerOf).
    choices :: Map.Map (DeckList.Section, DeckList.Choice) DeckList.Offer,
    -- | Whether a deck the builder edits may hold it: not a vanguard or
    -- scheme card (CR 313.1, 314.1) or a dungeon (CR 309.2). A conspiracy goes
    -- beside the deck (CR 315.2).
    buildable :: Bool
  }
  deriving (Eq, Show)

-- | A face as printed.
data Printed = MkPrinted
  { faceName :: Text.Text,
    faceCost :: Maybe ManaCost.ManaCost,
    -- | Its type line, as words.
    faceType :: Text.Text,
    -- | Its rules text, a line each.
    faceText :: [Text.Text],
    -- | Its power and toughness, loyalty or defense, or its vanguard
    -- modifiers, drawn.
    faceStats :: [Html.Html Void.Void]
  }
  deriving (Eq, Show)

faceNames :: Entry -> [Text.Text]
faceNames = fmap faceName . faces

-- | The first face's type line.
typeLine :: Entry -> Text.Text
typeLine = foldMap faceType . Maybe.listToMaybe . faces

-- | What the cards are filtered by; an empty field filters nothing.
data Query = MkQuery
  { text :: Text.Text,
    -- | The colours a card's must lie within.
    wanted :: Set.Set Color.Color,
    -- | The card types a card must have one of.
    kinds :: Set.Set CardType.CardType,
    -- | The mana value a card must have, 7 meaning 7 and up.
    valued :: Maybe Integer,
    -- | The names, case-folded, a card's must be among.
    among :: Maybe (Set.Set Text.Text),
    -- | Whether a basic land is kept though not among them, as every card
    -- pool admits it (CR 100.2b).
    withBasics :: Bool,
    pile :: Pile
  }
  deriving (Eq, Show)

-- | The deck a card must fit (pileOf).
data Pile
  = MkAnyPile
  | -- | This supplementary deck; nothing for the traditional one.
    MkPile (Maybe SideDeck.SideDeck)
  deriving (Eq, Show)

-- | A query finding every traditional card.
everything :: Query
everything = MkQuery Text.empty Set.empty Set.empty Nothing Nothing True (MkPile Nothing)

-- | How many more results each showing adds, and so how many are shown at
-- first.
cap :: Int
cap = 60

-- | The card as it is indexed; nothing for a synthetic one.
entryOf :: Card.Card -> Maybe Entry
entryOf c =
  let front = NonEmpty.head (Card.faces c)
      printed = fmap printedOf (NonEmpty.toList (Card.faces c))
      kindsOf = foldMap (TypeLine.types . Face.typeLine) (Card.faces c)
      outside = [CardType.Dungeon, CardType.Scheme, CardType.Vanguard]
   in if Card.synthetic c
        then Nothing
        else
          Just
            MkEntry
              { -- As a deck list writes it (Parun.DeckList.written).
                name = CardName.MkCardName (Text.intercalate (Text.pack " // ") (NonEmpty.toList (fmap (CardName.unwrap . Face.name) (EngineCard.combinedFaces c)))),
                faces = printed,
                cost = Face.manaCost (EngineCard.combined c),
                value = Quantity.manaValueOf (EngineCard.combined c),
                colours = CardColors.cardColors c,
                types = kindsOf,
                folded = Text.toCaseFold (Text.unlines (fmap faceName printed <> fmap faceType printed <> foldMap faceText printed)),
                buildable = not (Foldable.any (\x -> Set.member x kindsOf) outside),
                choices = choicesOf c,
                basic = Set.member (Supertype.Listed ListedSupertype.Basic) (TypeLine.supertypes (Face.typeLine front)) && Set.member CardType.Land (TypeLine.types (Face.typeLine front))
              }

-- | 'entryOf' from the card's printed parts (Registry.parsePrinted), which
-- read faster than the whole card; that is read only once the entry's choices
-- are.
entryRead :: Either Text.Text Card.Card -> Either Text.Text Card.Card -> Maybe Entry
entryRead printed whole = do
  entry <- either (const Nothing) entryOf printed
  pure entry {choices = foldMap choicesOf whole}

-- | The choices the card makes, in each section that reads one.
choicesOf :: Card.Card -> Map.Map (DeckList.Section, DeckList.Choice) DeckList.Offer
choicesOf c =
  Map.fromList
    ( do
        section <- [DeckList.Main, DeckList.Side, DeckList.Commander]
        choice <- [minBound .. maxBound]
        offer <- Maybe.maybeToList (DeckList.offerOf section choice c)
        pure ((section, choice), offer)
    )

printedOf :: Face.Face Card.Card -> Printed
printedOf face =
  MkPrinted
    { faceName = CardName.unwrap (Face.name face),
      faceCost = Face.manaCost face,
      faceType = typeWords (Face.typeLine face),
      faceText = foldMap Text.lines (Face.oracleText face),
      faceStats = Web.Card.printedStats face <> foldMap Web.Card.vanguardStats (Face.vanguard face)
    }

-- | The card each way of naming one means, case-folded: its name, its faces
-- joined, and each face, unless that is another card's name (Emeritus of
-- Conflict's Lightning Bolt).
aliasesOf :: Seq.Seq Entry -> Map.Map Text.Text CardName.CardName
aliasesOf entries =
  let naming names =
        Map.fromList
          ( do
              e <- Foldable.toList entries
              alias <- names e
              pure (Text.toCaseFold alias, name e)
          )
   in Map.unions
        [ naming (pure . CardName.unwrap . name),
          naming (pure . Text.intercalate (Text.pack " // ") . faceNames),
          naming faceNames
        ]

-- | The supplementary deck a card belongs in: a plane or phenomenon card's
-- planar deck (CR 901.3); nothing for a traditional card.
pileOf :: Entry -> Maybe SideDeck.SideDeck
pileOf e
  | Set.member CardType.Plane (types e) || Set.member CardType.Phenomenon (types e) = Just SideDeck.Planar
  | otherwise = Nothing

-- | A type line as words: supertypes and card types, then a dash and the
-- subtypes, if any.
typeWords :: TypeLine.TypeLine -> Text.Text
typeWords line =
  let front = fmap Oracle.Filter.supertypeWord (Set.toList (TypeLine.supertypes line)) <> fmap Oracle.Filter.cardTypeWord (Set.toList (TypeLine.types line))
   in Text.unwords (front <> (if Foldable.null (TypeLine.subtypes line) then [] else Text.pack "\x2014" : fmap Subtype.subtypeWord (TypeLine.subtypes line)))

-- | How many entries match, and the first `most` of them: those whose name
-- starts with the text, then those with it in a face's name, then those
-- with it anywhere else, each in the order given, which is by name.
search :: Int -> Query -> Seq.Seq Entry -> (Int, Seq.Seq Entry)
search most query entries =
  let needle = Text.toCaseFold (Text.strip (text query))
      rank e
        | Text.isPrefixOf needle (Text.toCaseFold (CardName.unwrap (name e))) = Just (0 :: Int)
        | Foldable.any (Text.isInfixOf needle . Text.toCaseFold) (faceNames e) = Just 1
        | Text.isInfixOf needle (folded e) = Just 2
        | otherwise = Nothing
      within e = Set.null (wanted query) || Set.isSubsetOf (colours e) (wanted query)
      ofKind e = Set.null (kinds query) || not (Set.disjoint (types e) (kinds query))
      fits e = case pile query of
        MkAnyPile -> True
        MkPile wantedPile -> pileOf e == wantedPile
      pooled e = (withBasics query && basic e) || maybe True (Set.member (Text.toCaseFold (CardName.unwrap (name e)))) (among query)
      atValue e = maybe True (\v -> if v >= 7 then value e >= 7 else value e == v) (valued query)
      -- Stable, so each rank keeps the entries' own order.
      ranked =
        Seq.sortOn
          fst
          ( Seq.fromList
              ( do
                  e <- Foldable.toList entries
                  Monad.guard (fits e)
                  Monad.guard (pooled e)
                  Monad.guard (within e)
                  Monad.guard (ofKind e)
                  Monad.guard (atValue e)
                  Just r <- [rank e]
                  pure (r, e)
              )
          )
   in (Seq.length ranked, fmap snd (Seq.take most ranked))
