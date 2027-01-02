{-# LANGUAGE Safe #-}

-- Building a card from one record of script/ingest/candidates.jq's reduction of
-- MTGJSON (#9), for a card of a single face whose text is keywords alone; and
-- reading any card's printed characteristics, for `parun read`. Everything here
-- reads a field MTGJSON carries as structured data (CR 202.1, CR 205) or a
-- keyword 'Parun.Oracle.Keyword' lists; a word it does not know disqualifies
-- the card rather than being guessed at.
module Parun.Ingest where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Legality as Legality.Codec
import qualified Parun.Engine.Card as EngineCard
import qualified Parun.Engine.ManaSymbolText as ManaSymbolText
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Oracle.Face as Oracle.Face
import qualified Parun.Oracle.Keyword as Oracle.Keyword
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.Legality as Legality
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.ManaType as ManaType
import qualified Parun.Types.Power as Power
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Toughness as Toughness
import qualified Parun.Types.TypeLine as TypeLine
import qualified Parun.Types.Vanguard as Vanguard
import qualified Text.Read as Read

-- | The card a candidate record means, its Oracle text verbatim (empty where
-- MTGJSON has none), or why it is not one this builds.
candidate :: Value.Value -> Either Text.Text Card.Card
candidate value = do
  fields <- Common.asObject value
  Foldable.for_ (Common.optionalField "faces" fields) (const (Left (Text.pack "faces: more than one")))
  (face, printedPower, printedToughness) <- printed value
  power <- traverse (fmap Power.MkPower . literal) printedPower
  toughness <- traverse (fmap Toughness.MkToughness . literal) printedToughness
  keywords <- traverse keyword (Normalise.normalise (Face.typeLine face) (Face.name face) (Maybe.fromMaybe Text.empty (Face.oracleText face)))
  let keyworded = face {Face.power = power, Face.toughness = toughness, Face.keywords = Map.fromListWith (+) (fmap (\k -> (k, 1)) keywords)}
  pure Card.MkCard {Card.synthetic = False, Card.unCard = False, Card.variant = Nothing, Card.layout = Layout.Normal, Card.faces = keyworded :| []}

-- | The face a candidate record prints, no rules text read: its name, Oracle
-- text verbatim (empty where MTGJSON has none), mana cost, colour indicator,
-- type line, loyalty (CR 306.5a), defense (CR 310.4a) and a vanguard's two
-- modifiers (CR 313.6, CR 313.7); with its
-- power and toughness as printed, which it leaves off the face.
printed :: Value.Value -> Either Text.Text (Face.Face Card.Card, Maybe Text.Text, Maybe Text.Text)
printed value = do
  fields <- Common.asObject value
  let nullable key = case Common.optionalField key fields of
        Nothing -> Right Nothing
        Just (Value.Null _) -> Right Nothing
        Just v -> fmap Just (Common.asText v)
      words' key = Common.field key fields >>= Common.asArray >>= traverse Common.asText
  name <- Common.field "name" fields >>= Common.asText
  cost <- nullable "manaCost" >>= traverse manaCost
  indicator <- case Common.optionalField "colorIndicator" fields of
    Nothing -> Right []
    Just (Value.Null _) -> Right []
    Just v -> Common.asArray v >>= traverse Common.asText >>= traverse colour
  -- MTGJSON lists an unlisted supertype, Orb of Origin's Poly, among the types.
  (strays, typeNames) <- fmap (List.partition (\word -> Map.member (Text.unpack word) supertypeWords)) (words' "types")
  supertypes <- words' "supertypes" >>= traverse (enumWord supertypeWords "supertype") . (<> strays)
  types <- traverse (enumWord typeWords "type") typeNames
  subtypes <- words' "subtypes" >>= traverse (enumWord subtypeWords "subtype")
  power <- nullable "power"
  toughness <- nullable "toughness"
  loyal <- nullable "loyalty" >>= traverse loyalty
  defended <- nullable "defense" >>= traverse (fmap Defense.MkDefense . natural "defense")
  text <- fmap (Maybe.fromMaybe Text.empty) (nullable "text")
  hand <- nullable "hand" >>= traverse modifier
  life <- nullable "life" >>= traverse modifier
  vanguard <- case (hand, life) of
    (Nothing, Nothing) -> Right Nothing
    (Just h, Just l) -> Right (Just Vanguard.MkVanguard {Vanguard.handModifier = h, Vanguard.lifeModifier = l})
    _ -> Left (Text.pack "vanguard: one modifier without the other")
  let typeLine =
        TypeLine.MkTypeLine
          { TypeLine.supertypes = Set.fromList (supertypes :: [Supertype.Supertype]),
            TypeLine.types = Set.fromList (types :: [CardType.CardType]),
            TypeLine.subtypes = ListUtils.nubOrd (subtypes :: [Subtype.Subtype])
          }
  pure ((Oracle.Face.bare (CardName.MkCardName name) (Just text) cost (Set.fromList indicator) typeLine Nothing Nothing Map.empty) {Face.loyalty = loyal, Face.defense = defended, Face.vanguard = vanguard}, power, toughness)

-- | A record's layout and each face it prints ('printed'): those of its
-- @faces@, or for a normal card the record's own.
printedFaces :: Value.Value -> Either Text.Text (Layout.Layout, [(Face.Face Card.Card, Maybe Text.Text, Maybe Text.Text)])
printedFaces value = do
  fields <- Common.asObject value
  case Common.optionalField "faces" fields of
    Nothing -> fmap ((,) Layout.Normal . pure) (printed value)
    Just listed -> do
      faces <- Common.asArray listed >>= traverse printed
      named <- Common.field "layout" fields >>= Common.asText
      let has subtype = Foldable.any (\(face, _, _) -> Foldable.elem subtype (TypeLine.subtypes (Face.typeLine face))) faces
      kind <- case Text.unpack named of
        -- CR 709.5: a Room is a split card whose halves share a type line.
        "split" -> Right (if has (Subtype.Listed ListedSubtype.Room) then Layout.Room Nothing else Layout.Split)
        -- CR 702.127a: aftermath is a keyword of an ordinary split card's half.
        "aftermath" -> Right Layout.Split
        "flip" -> Right Layout.Flip
        -- CR 721.1: an omen card, which MTGJSON calls an adventure.
        "adventure" -> Right (if has (Subtype.Listed ListedSubtype.Omen) then Layout.Omen else Layout.Adventure)
        "prepare" -> Right Layout.Preparation
        "transform" -> Right Layout.Transforming
        "modal_dfc" -> Right Layout.ModalDoubleFaced
        "meld" -> fmap (Layout.Meld . CardName.MkCardName) (Common.field "meldsWith" fields >>= Common.asText)
        _ -> Left (Text.pack "layout: " <> named)
      pure (kind, faces)

-- | The permanent a meld card's pair makes (CR 713.1b), from a record giving it.
melded :: Value.Value -> Either Text.Text (Maybe (Face.Face Card.Card, Maybe Text.Text, Maybe Text.Text))
melded value = Common.asObject value >>= traverse printed . Common.optionalField "melded"

-- | The names in a card's spellbook, which its text does not say, from a record
-- giving them, a card of two faces by its first.
spellbook :: Value.Value -> Either Text.Text [CardName.CardName]
spellbook value = Common.asObject value >>= maybe (Right []) (Common.asArray Monad.>=> traverse (fmap (CardName.MkCardName . fst . Text.Extra.breakOn (Text.pack " // ")) . Common.asText)) . Common.optionalField "spellbook"

-- | Every face's Oracle text from the reduction's @texts@, keyed by card name
-- (faces joined by " // ") and face name; and, for a face name only one text
-- goes with, by face name alone, for a card the pool joins differently. A
-- spell face reprinting a card (Replenish on Eiganjo Dynastorian) is that
-- card, but MTGJSON can drop its reminder text there; Saw is a face of Smelt
-- // Herd // Saw and a different card of its own. A card and face name keeps
-- every text it carries: 'stamp' fails on two rather than picking one (Very
-- Cryptic Command).
texts :: Value.Value -> Either Text.Text (Map.Map (Text.Text, Text.Text) (Set.Set Text.Text), Map.Map Text.Text Text.Text)
texts value =
  let entry v = do
        fields <- Common.asObject v
        card <- Common.field "card" fields >>= Common.asText
        name <- Common.field "name" fields >>= Common.asText
        text <- Common.field "text" fields >>= Common.asText
        pure (card, name, text)
   in do
        entries <- Common.asArray value >>= traverse entry
        let byFace = Map.fromListWith Set.union (fmap (\(_, name, text) -> (name, Set.singleton text)) entries)
        pure
          ( Map.fromListWith Set.union (fmap (\(card, name, text) -> ((card, name), Set.singleton text)) entries),
            Map.mapMaybe (\set -> case Set.toList set of [one] -> Just one; _ -> Nothing) byFace
          )

-- | The one text 'texts' holds for a card and face name, if any; Left naming
-- both when it holds more than one.
exactText :: Map.Map (Text.Text, Text.Text) (Set.Set Text.Text) -> (Text.Text, Text.Text) -> Either Text.Text (Maybe Text.Text)
exactText exact key@(card, name) = case foldMap Set.toList (Map.lookup key exact) of
  [] -> Right Nothing
  [text] -> Right (Just text)
  _ -> Left (Text.pack "texts: more than one for " <> card <> Text.pack " (" <> name <> Text.pack ")")

-- | Each card's legalities from the reduction's @legalities@, keyed by
-- Parun.Engine.Card.cardKey, then by pool.
legalities :: Value.Value -> Either Text.Text (Map.Map Text.Text (Map.Map Text.Text Legality.Legality))
legalities value =
  let entry v = do
        fields <- Common.asObject v
        card <- Common.field "card" fields >>= Common.asText
        pools <- Common.field "legalities" fields >>= Codec.decode (Common.textMap id Right Legality.Codec.codec)
        pure (card, pools)
   in fmap Map.fromList (Common.asArray value >>= traverse entry)

-- | Those of 'legalities' that are of these cards. A variant (Card.variant) is in
-- no format's pool, which the reduction can't say under its key.
pooled :: [Card.Card] -> Map.Map Text.Text (Map.Map Text.Text a) -> Map.Map Text.Text (Map.Map Text.Text a)
pooled cards every =
  let (variants, others) = List.partition (Maybe.isJust . Card.variant) cards
      keys = Set.fromList . fmap EngineCard.cardKey
   in Map.union (Map.restrictKeys every (keys others)) (Map.fromSet (const Map.empty) (keys variants))

-- | The card with each face's Oracle text set from 'texts', where it has one;
-- Left where 'exactText' finds two. A variant (Card.variant) keeps the text it
-- has: the reduction's one is the other card's of its name. Where it has
-- several, they are the variants' (Ineffable Blessing), so Left where none is the
-- face's.
stamp :: (Map.Map (Text.Text, Text.Text) (Set.Set Text.Text), Map.Map Text.Text Text.Text) -> Card.Card -> Either Text.Text Card.Card
stamp (exact, byFace) card =
  let stampFace face = do
        let name = CardName.unwrap (Face.name face)
        own <- exactText exact (EngineCard.cardKey card, name)
        pure (maybe face (\text -> face {Face.oracleText = Just text}) (Foldable.asum [own, Map.lookup name byFace]))
      -- 'texts' keys a card by its name alone.
      plain = EngineCard.cardKey card {Card.variant = Nothing}
      matched face =
        let name = CardName.unwrap (Face.name face)
            known = Map.findWithDefault Set.empty (plain, name) exact
         in Monad.when (Set.size known > 1 && Set.disjoint known (foldMap Set.singleton (Face.oracleText face))) $
              Left (Text.pack "texts: none is the text of " <> EngineCard.cardKey card)
   in if Maybe.isJust (Card.variant card) then card <$ traverse matched (Card.faces card) else fmap (\faces -> card {Card.faces = faces}) (traverse stampFace (Card.faces card))

-- | A line of normalised Oracle text as the keyword it names: a bare one, or
-- one whose payload is a number, a mana cost (CR 107.4) or both, read by
-- printing each keyword that payload could make and keeping the one that
-- prints the line back.
keyword :: Text.Text -> Either Text.Text Keyword.Keyword
keyword line = case Map.lookup line byPrinted of
  Just k -> Right k
  Nothing -> case filter ((== [line]) . fmap Text.toLower . Oracle.Keyword.printed Text.empty) (payloaded line) of
    [k] -> Right k
    _ -> Left (Text.pack "text: " <> line)

byPrinted :: Map.Map Text.Text Keyword.Keyword
byPrinted =
  Map.fromList
    ( do
        k <- Oracle.Keyword.standalone <> Oracle.Keyword.landwalks
        [p] <- [Oracle.Keyword.printed Text.empty k]
        pure (Text.toLower p, k)
    )

-- | Every keyword the line's last word could be the payload of: "3" in "crew
-- 3", "{2}{w}" in "ward {2}{w}", "1\8212{1}{w}" in "reinforce 1\8212{1}{w}".
payloaded :: Text.Text -> [Keyword.Keyword]
payloaded line =
  let payload = snd (Text.Extra.breakOnEnd (Text.pack " ") line)
      number t = do
        Monad.guard (not (Text.null t))
        Monad.guard (Text.all Char.isDigit t)
        Just n <- [Read.readMaybe (Text.unpack t)]
        pure n
      cost t = do
        Monad.guard (Text.isPrefixOf (Text.pack "{") t)
        Right m <- [manaCost (Text.toUpper t)]
        pure (Cost.MkCost {Cost.mana = Just m, Cost.components = []})
   in case Text.Extra.breakOn (Text.pack "\8212") payload of
        (n, rest)
          | not (Text.null rest) ->
              ( do
                  a <- if Text.toUpper n == Text.pack "X" then [Nothing] else Just <$> number n
                  c <- cost (Text.drop 1 rest)
                  f <- Oracle.Keyword.numberedCostedKeywords
                  Maybe.maybeToList (f a c)
              )
          | otherwise ->
              ( do
                  a <- number payload
                  f <- Oracle.Keyword.numberedKeywords
                  pure (f a)
              )
                <> do
                  c <- cost payload
                  f <- Oracle.Keyword.costedKeywords
                  pure (f c)

-- | A type-line word as the enumerated constructor it spells: words joined and
-- everything but letters dropped, so "Assembly-Worker" is AssemblyWorker and
-- "Urza's" is Urzas.
enumWord :: Map.Map String a -> String -> Text.Text -> Either Text.Text a
enumWord known kind word =
  let spelled = Foldable.concatMap (filter Char.isAlpha . capitalise . Text.unpack) (Text.split (\y -> Foldable.elem y (" -" :: String)) word)
      capitalise s = case s of
        c : rest -> Char.toUpper c : rest
        [] -> []
   in maybe (Left (Text.pack (kind <> ": ") <> word)) Right (Map.lookup spelled known)

-- | Every constructor by its spelling, for 'enumWord'.
spellings :: (a -> String) -> [a] -> Map.Map String a
spellings name = Map.fromList . fmap (\x -> (name x, x))

-- Each table is built once.
supertypeWords :: Map.Map String Supertype.Supertype
supertypeWords = spellings Supertype.name Supertype.every

typeWords :: Map.Map String CardType.CardType
typeWords = spellings show [minBound .. maxBound]

subtypeWords :: Map.Map String Subtype.Subtype
subtypeWords = spellings Subtype.name Subtype.every

-- | A color indicator's letter (CR 204, CR 105.1).
colour :: Text.Text -> Either Text.Text Color.Color
colour t = case Text.unpack t of
  [c] | Just (ManaType.Colored x) <- ManaSymbolText.manaType c -> Right x
  _ -> Left (Text.pack "color indicator: " <> t)

-- | A printed power or toughness that is a plain number. Anything else
-- disqualifies, a star (CR 208.2) above all.
literal :: Text.Text -> Either Text.Text Quantity.Quantity
literal t =
  if not (Text.null t) && Text.all Char.isDigit t
    then maybe (Left (Text.pack "power/toughness: " <> t)) (Right . Quantity.Literal) (Read.readMaybe (Text.unpack t))
    else Left (Text.pack "power/toughness: " <> t)

-- | A printed loyalty: a number, or an X (Nissa, Steward of Elements).
loyalty :: Text.Text -> Either Text.Text Loyalty.Loyalty
loyalty t
  | t == Text.pack "X" = Right Loyalty.Variable
  | t == Text.pack "*" = Right Loyalty.Star
  | otherwise = fmap Loyalty.Literal (natural "loyalty" t)

-- | A printed whole number.
natural :: String -> Text.Text -> Either Text.Text Natural.Natural
natural kind t =
  let bad = Left (Text.pack (kind <> ": ") <> t)
   in if not (Text.null t) && Text.all Char.isDigit t then maybe bad Right (Read.readMaybe (Text.unpack t)) else bad

-- | A vanguard modifier as MTGJSON prints it, signed (CR 313.6, CR 313.7):
-- @+3@, @-8@ or @0@.
modifier :: Text.Text -> Either Text.Text Integer
modifier t = maybe (Left (Text.pack "modifier: " <> t)) Right (Read.readMaybe (Text.unpack (Maybe.fromMaybe t (Text.stripPrefix (Text.pack "+") t))))

-- | A mana cost in MTGJSON's spelling, "{2}{W}{W}" (CR 202.1, CR 107.4). The
-- pool writes {0} as a cost of no symbols, which is still a cost, unlike a
-- land's absent one.
manaCost :: Text.Text -> Either Text.Text ManaCost.ManaCost
manaCost t =
  let symbols = filter (not . Text.null) . fmap (Text.dropWhile (== '{')) . Text.Extra.splitOn (pure '}')
      bad s = Left (Text.pack "mana symbol: {" <> s <> Text.pack "}")
      symbol s = maybe (bad s) Right (ManaSymbolText.symbol s)
   in case Text.uncons t of
        Nothing -> Right (ManaCost.MkManaCost [])
        Just _ -> fmap (ManaCost.MkManaCost . filter (/= ManaSymbol.Generic 0)) (traverse symbol (symbols t))
