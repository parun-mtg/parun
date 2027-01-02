{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Ingest, and Parun.Oracle against the pool and the keyword codec:
-- every card file Parun.Oracle renders against its Oracle text (#9, #5477).
-- Parun.OracleSpec covers Parun.Oracle on hand-built cards.
module Parun.IngestSpec where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Proxy as Proxy
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Keyword as Codec.Keyword
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Ingest as Ingest
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.JsonSchema.Name as Name
import qualified Parun.JsonSchema.Schema as Schema
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Keyword as Keyword
import qualified Parun.OracleReadingSpec as OracleReadingSpec
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Cycling as Cycling
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Defense as Defense
import qualified Parun.Types.Devour as Devour
import qualified Parun.Types.Emerge as Emerge
import qualified Parun.Types.Equip as Equip
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.Layout as Layout
import qualified Parun.Types.Loyalty as Loyalty
import qualified Parun.Types.TypeLine as TypeLine

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> [(FilePath, Either Text.Text Card.Card)] -> OracleReadingSpec.Survey -> n ()
spec s dataRoot corpus survey = Spec.describe s "Parun.Ingest" $ do
  -- The cards the suite already loaded, so no test reads the root again.
  let registry = Registry.registryOver (Registry.rootIn dataRoot) corpus :: Registry.Registry IO

  Foldable.for_ survey $ \(part, within, whole) -> Spec.describe s part $ do
    -- The invariant the renderer exists for: each face of a card it renders
    -- says what the face's Oracle text says, in one of the wordings Oracle uses
    -- for it.
    Spec.it s "each card that renders says what its Oracle text says" $ do
      let rendered = Maybe.mapMaybe (\c -> fmap (fmap ((,) (OracleReadingSpec.slug c))) (OracleReadingSpec.disagreements c)) whole
      Spec.assertBool s (not (Foldable.null rendered)) "no card renders"
      Spec.assertEq s (Foldable.concat rendered) []

    -- The check above passes over a card that does not render, so each has an
    -- empty marker, data/oracle-unrendered/SLUG.txt, one path per card so that
    -- parallel branches cannot conflict. A card that renders may keep its
    -- marker, since a renderer change and a card can land in either order;
    -- `parun oracle` syncs them. A listed card's rendered abilities go
    -- unchecked; see #5488.
    Spec.it s "each card that does not render is listed and each marker names a pool card" $ do
      let root = Registry.rootIn dataRoot
      markers <- Directory.listDirectory (root <> "/../oracle-unrendered")
      let listed = Set.fromList (filter within (fmap ((\name -> Text.unpack (Maybe.fromMaybe name (Text.stripSuffix (Text.pack ".txt") name))) . Text.pack) markers))
      let unrendered = Set.fromList (fmap OracleReadingSpec.slug (filter (Maybe.isNothing . OracleReadingSpec.disagreements) whole))
          pool = Set.fromList (fmap OracleReadingSpec.slug whole)
      Spec.assertEqWith s "listed, but is no pool card (run `parun oracle`)" (Set.toList (Set.difference listed pool)) []
      Spec.assertEqWith s "does not render, but unlisted (run `parun oracle`)" (Set.toList (Set.difference unrendered listed)) []

  -- `parun ingest` stamps the text on every card MTGJSON has; a dungeon (CR
  -- 309) is not among them, since MTGJSON files dungeons with the tokens.
  Spec.it s "every face of the reference carries its Oracle text" $ do
    let missing =
          do
            entry@(_, Right card) <- corpus
            Monad.guard (Maybe.isJust (Registry.referenceCard entry))
            face <- NonEmpty.toList (Card.faces card)
            Monad.guard (Maybe.isNothing (Face.oracleText face))
            Monad.guard (Set.notMember CardType.Dungeon (TypeLine.types (Face.typeLine face)))
            pure (Text.unpack (CardName.unwrap (Face.name face)))
    Spec.assertEq s missing []

  Spec.it s "render answers for a pool card it renders, each face apart" $ do
    elves <- Registry.named registry "Llanowar Elves"
    Spec.assertEq s (fmap (fmap Oracle.render) elves) (Right (Just (Just (Text.pack "{T}: Add {G}."))))
    angel <- Registry.named registry "Serra Angel"
    Spec.assertEq s (fmap (fmap Oracle.render) angel) (Right (Just (Just (Text.pack "Flying\nVigilance"))))
    wax <- Registry.named registry "Wax"
    Spec.assertEq s (fmap (fmap Oracle.render) wax) (Right (Just (Just (Text.pack "Target creature gets +2/+2 until end of turn.\n//\nDestroy target enchantment."))))

  Spec.it s "each standalone keyword prints as its codec tag spells it" $
    Foldable.for_
      Keyword.standalone
      ( \k -> case Keyword.printed (Text.pack "X") k of
          [p] -> Spec.assertEqWith s (show k) (Codec.encode Codec.Keyword.codec k) (Common.nullary (tagOf p))
          _ -> Spec.assertFailure s (show k <> ": not one printed form")
      )

  -- The witness that 'Keyword.standalone' is complete: every arm the keyword
  -- codec accepts with no value is listed, or is one of the three whose bare
  -- form prints a parameter or is never printed at all.
  Spec.it s "standalone lists every keyword the codec writes as a bare tag" $ do
    let unprinted = [Keyword.Type.Bloodthirst Nothing, Keyword.Type.Modular Nothing, Keyword.Type.Suspend Nothing]
    case bareTags (Define.run (Codec.schema Codec.Keyword.codec)) of
      Left reason -> Spec.assertFailure s (Text.unpack reason)
      Right tags -> do
        Spec.assertEq s (Foldable.length tags) (Foldable.length Keyword.standalone + Foldable.length unprinted)
        Foldable.for_ tags $ \tag -> case Codec.decode Codec.Keyword.codec (Common.nullary tag) of
          Left reason -> Spec.assertFailure s (tag <> ": " <> Text.unpack reason)
          Right k -> Spec.assertBool s (Foldable.elem k Keyword.standalone || Foldable.elem k unprinted) (tag <> ": not in Parun.Oracle.Keyword.standalone")

  -- The witness that the payload tables are complete over the pool: every
  -- keyword a pool card carries that prints as one line of a name and a
  -- number, a mana cost (CR 107.4) or both reads back as itself, except where
  -- the name carries a filter (devour, splice, craft, typecycling, and equip and
  -- emerge with a quality) or the payload means more than it prints (backup, CR
  -- 702.165a; specialize).
  Spec.it s "keyword reads back each pool keyword printed with a number or a mana cost" $ do
    let excluded k = case k of
          Keyword.Type.Backup _ -> True
          Keyword.Type.Devour d -> Maybe.isJust (Devour.quality d)
          Keyword.Type.Splice _ -> True
          Keyword.Type.Craft _ -> True
          Keyword.Type.Specialize _ -> True
          Keyword.Type.Cycling c -> Maybe.isJust (Cycling.searchFor c)
          Keyword.Type.Equip e -> Maybe.isJust (Equip.quality e)
          Keyword.Type.Emerge e -> Maybe.isJust (Emerge.quality e)
          _ -> False
        keywords =
          Set.fromList
            ( do
                (_, Right card) <- corpus
                face <- NonEmpty.toList (Card.faces card)
                k <- Map.keys (Face.keywords face)
                Monad.guard (not (excluded k))
                pure k
            )
        lines' = do
          k <- Set.toList keywords
          [p] <- [Keyword.printed Text.empty k]
          Monad.guard (payloaded (Text.toLower p))
          pure (k, Text.toLower p)
        payloaded :: Text.Text -> Bool
        payloaded line = case Text.Extra.breakOnEnd (Text.pack " ") line of
          (name, payload) -> Text.all (\c -> Char.isLetter c || Foldable.elem c (" -" :: String)) name && not (Text.null payload) && Text.all (\c -> Char.isAlphaNum c || Foldable.elem c ("{}/\8212" :: String)) payload && Text.any (\c -> Char.isDigit c || c == '{') payload
    Spec.assertBool s (Foldable.length lines' > 50) "too few payload keywords in the pool"
    Spec.assertEq
      s
      (fmap (Bifunctor.first show) (filter (\(k, line) -> Ingest.keyword line /= Right k) lines'))
      []

  -- Each record as script/ingest/candidates.jq writes it, against a card
  -- written by hand and checked against Scryfall, so the two are independent.
  -- Rograkh is red only by its color indicator (CR 204), and it and
  -- Ornithopter cost {0}, which the pool writes as a cost of no symbols.
  -- Mountain Goat's mountainwalk is a landwalk over a basic land type (CR
  -- 702.14a). The rest carry a keyword's payload: a number, a mana cost, or
  -- both (CR 702.62a), Ainok Tracker's beside a bare keyword.
  Spec.it s "candidate builds the card the pool holds" $ do
    Foldable.for_
      [ ("Mountain Goat", "{\"name\":\"Mountain Goat\",\"manaCost\":\"{R}\",\"colorIndicator\":null,\"supertypes\":[],\"types\":[\"Creature\"],\"subtypes\":[\"Goat\"],\"power\":\"1\",\"toughness\":\"1\",\"text\":\"Mountainwalk (This creature can't be blocked as long as defending player controls a Mountain.)\"}"),
        ("Ornithopter", "{\"name\":\"Ornithopter\",\"manaCost\":\"{0}\",\"colorIndicator\":null,\"supertypes\":[],\"types\":[\"Artifact\",\"Creature\"],\"subtypes\":[\"Thopter\"],\"power\":\"0\",\"toughness\":\"2\",\"text\":\"Flying\"}"),
        ("Rograkh, Son of Rohgahh", "{\"name\":\"Rograkh, Son of Rohgahh\",\"manaCost\":\"{0}\",\"colorIndicator\":[\"R\"],\"supertypes\":[\"Legendary\"],\"types\":[\"Creature\"],\"subtypes\":[\"Kobold\",\"Warrior\"],\"power\":\"0\",\"toughness\":\"1\",\"text\":\"First strike, menace, trample\\nPartner (You can have two commanders if both have partner.)\"}"),
        ("Consulate Dreadnought", "{\"name\":\"Consulate Dreadnought\",\"manaCost\":\"{1}\",\"colorIndicator\":null,\"supertypes\":[],\"types\":[\"Artifact\"],\"subtypes\":[\"Vehicle\"],\"power\":\"7\",\"toughness\":\"11\",\"text\":\"Crew 6 (Tap any number of creatures you control with total power 6 or more: This Vehicle becomes an artifact creature until end of turn.)\"}"),
        ("Barkhide Mauler", "{\"name\":\"Barkhide Mauler\",\"manaCost\":\"{4}{G}\",\"colorIndicator\":null,\"supertypes\":[],\"types\":[\"Creature\"],\"subtypes\":[\"Beast\"],\"power\":\"4\",\"toughness\":\"4\",\"text\":\"Cycling {2} ({2}, Discard this card: Draw a card.)\"}"),
        ("Ainok Tracker", "{\"name\":\"Ainok Tracker\",\"manaCost\":\"{5}{R}\",\"colorIndicator\":null,\"supertypes\":[],\"types\":[\"Creature\"],\"subtypes\":[\"Dog\",\"Scout\"],\"power\":\"3\",\"toughness\":\"3\",\"text\":\"First strike\\nMorph {4}{R} (You may cast this card face down as a 2/2 creature for {3}. Turn it face up any time for its morph cost.)\"}"),
        ("Durkwood Baloth", "{\"name\":\"Durkwood Baloth\",\"manaCost\":\"{4}{G}{G}\",\"colorIndicator\":null,\"supertypes\":[],\"types\":[\"Creature\"],\"subtypes\":[\"Beast\"],\"power\":\"5\",\"toughness\":\"5\",\"text\":\"Suspend 5\8212{G} (Rather than cast this card from your hand, you may pay {G} and exile it with five time counters on it. At the beginning of your upkeep, remove a time counter. When the last is removed, you may cast it without paying its mana cost. It has haste.)\"}")
      ]
      $ \(name, json) -> do
        card <- Registry.named registry name
        case (Common.parse (Text.pack json), card) of
          (Right value, Right (Just expected)) -> Spec.assertEqWith s name (Right expected) (Ingest.candidate value)
          _ -> Spec.assertFailure s (name <> ": no record or no card")

  -- Replenish is reprinted as the spell face of Eiganjo Dynastorian, whose
  -- entry drops the reminder text; the card's own entry wins.
  Spec.it s "stamp prefers the entry naming the card itself" $ do
    replenish <- Registry.named registry "Replenish"
    let own = "Return all enchantment cards from your graveyard to the battlefield. (Auras with nothing to enchant remain in your graveyard.)"
        json = "[{\"card\":\"Eiganjo Dynastorian // Replenish\",\"name\":\"Replenish\",\"text\":\"Return all enchantment cards from your graveyard to the battlefield.\"},{\"card\":\"Replenish\",\"name\":\"Replenish\",\"text\":\"" <> own <> "\"}]"
        unstamped c = c {Card.faces = fmap (\f -> f {Face.oracleText = Nothing}) (Card.faces c)}
    case (Common.parse (Text.pack json) >>= Ingest.texts, replenish) of
      (Right known, Right (Just card)) -> Spec.assertEq s (fmap (Face.oracleText . NonEmpty.head . Card.faces) (Ingest.stamp known (unstamped card))) (Right (Just (Text.pack own)))
      _ -> Spec.assertFailure s "Replenish: no texts or no card"

  -- MTGJSON files Red Herring's playtest printing under the real card's name;
  -- two texts under one card and face name fail the stamp rather than the
  -- later one winning, and the same text twice is one.
  Spec.it s "stamp rejects two texts under one card and face name" $ do
    herring <- Registry.named registry "Red Herring"
    let entry text = "{\"card\":\"Red Herring\",\"name\":\"Red Herring\",\"text\":\"" <> text <> "\"}"
        stamped entries card = Common.parse (Text.pack ("[" <> List.intercalate "," (fmap entry entries) <> "]")) >>= Ingest.texts >>= \known -> Ingest.stamp known card
        unstamped c = c {Card.faces = fmap (\f -> f {Face.oracleText = Nothing}) (Card.faces c)}
    case herring of
      Right (Just card) -> do
        Spec.assertEq s (stamped ["A", "B", "B"] card) (Left (Text.pack "texts: more than one for Red Herring (Red Herring)"))
        Spec.assertEq s (fmap (Face.oracleText . NonEmpty.head . Card.faces) (stamped ["B", "B"] (unstamped card))) (Right (Just (Text.pack "B")))
      _ -> Spec.assertFailure s "Red Herring: no card"

  -- Ineffable Blessing's six cards are one name to MTGJSON.
  Spec.it s "stamp matches a variant by its text among those of its name" $ do
    blessing <- Registry.named registry "Ineffable Blessing (d)"
    case blessing of
      Right (Just card) -> do
        let own = foldMap Text.unpack (Face.oracleText (NonEmpty.head (Card.faces card)))
            entry text = Common.render (Codec.encode (Common.textMap id Right Common.text) (Map.fromList (fmap (Bifunctor.bimap Text.pack Text.pack) [("card", "Ineffable Blessing"), ("name", "Ineffable Blessing"), ("text", text)])))
            stamped entries = Common.parse (Text.pack "[" <> Text.intercalate (Text.pack ",") (fmap entry entries) <> Text.pack "]") >>= Ingest.texts >>= \known -> Ingest.stamp known card
        Spec.assertEqWith s "its own among them" (stamped ["A", own]) (Right card)
        Spec.assertEqWith s "none its own" (stamped ["A", "B"]) (Left (Text.pack "texts: none is the text of Ineffable Blessing (d)"))
        Spec.assertEqWith s "one alone, another card's" (stamped ["A"]) (Right card)
      _ -> Spec.assertFailure s "Ineffable Blessing (d): no card"

  -- `parun ingest` rewrites a pool file its stamp changes, so a hand-written
  -- text must be MTGJSON's verbatim: Blue Mage's Cane's prints Job select
  -- without the reminder its siblings carry (#8814). The record is MTGJSON's,
  -- checked against Scryfall.
  Spec.it s "stamp leaves a hand-written card's Oracle text as the pool holds it" $ do
    cane <- Registry.named registry "Blue Mage's Cane"
    let json = "[{\"card\":\"Blue Mage's Cane\",\"name\":\"Blue Mage's Cane\",\"text\":\"Job select\\nEquipped creature gets +0/+2, is a Wizard in addition to its other types, and has \\\"Whenever this creature attacks, exile up to one target instant or sorcery card from defending player's graveyard. If you do, copy it. You may cast the copy by paying {3} rather than paying its mana cost.\\\"\\nSpirit of the Whalaqee \8212 Equip {2}\"}]"
    case (Common.parse (Text.pack json) >>= Ingest.texts, cane) of
      (Right known, Right (Just card)) -> Spec.assertEq s (Ingest.stamp known card) (Right card)
      _ -> Spec.assertFailure s "Blue Mage's Cane: no texts or no card"

  Spec.it s "candidate leaves out a card it would have to guess at" $ do
    let reason json = Common.parse (Text.pack json) >>= Monad.void . Ingest.candidate
    Spec.assertEq s (reason "{\"name\":\"X\",\"manaCost\":\"{1}\",\"supertypes\":[],\"types\":[\"Creature\"],\"subtypes\":[],\"power\":\"1\",\"toughness\":\"1\",\"text\":\"Ward\8212Pay 3 life\"}") (Left (Text.pack "text: ward\8212pay 3 life"))
    Spec.assertEq s (reason "{\"name\":\"X\",\"manaCost\":\"{1}\",\"supertypes\":[],\"types\":[\"Artifact\"],\"subtypes\":[\"Equipment\"],\"text\":\"Equip legendary creature {1}\"}") (Left (Text.pack "text: equip legendary creature {1}"))
    Spec.assertEq s (reason "{\"name\":\"X\",\"manaCost\":\"{1}\",\"supertypes\":[],\"types\":[\"Creature\"],\"subtypes\":[],\"power\":\"*\",\"toughness\":\"1\",\"text\":null}") (Left (Text.pack "power/toughness: *"))
    Spec.assertEq s (reason "{\"name\":\"X // Y\",\"faces\":[]}") (Left (Text.pack "faces: more than one"))
    Spec.assertEq s (reason "{\"name\":\"X\",\"manaCost\":null,\"supertypes\":[],\"types\":[\"Vanguard\"],\"subtypes\":[],\"text\":null,\"hand\":\"+1\"}") (Left (Text.pack "vanguard: one modifier without the other"))
    Spec.assertEq s (reason "{\"name\":\"X\",\"manaCost\":\"{1}\",\"supertypes\":[],\"types\":[\"Creature\"],\"subtypes\":[\"Nonesuch\"],\"power\":\"1\",\"toughness\":\"1\",\"text\":null}") (Left (Text.pack "subtype: Nonesuch"))

  -- MTGJSON's names for the layouts, with what tells two of one name apart: a
  -- Room by its subtype (CR 709.5), an omen card by its own (CR 721.1), a meld
  -- card's counterpart (CR 713.1a).
  Spec.it s "printedFaces reads a record's layout" $ do
    let face subtypes = "{\"name\":\"X\",\"manaCost\":null,\"supertypes\":[],\"types\":[],\"subtypes\":[" <> subtypes <> "],\"text\":null}"
        read_ fields faces = Common.parse (Text.pack ("{\"name\":\"X // X\"," <> fields <> "\"faces\":[" <> List.intercalate "," faces <> "]}")) >>= Ingest.printedFaces >>= \(layout, each) -> Right (layout, Foldable.length each)
        two fields subtype = read_ ("\"layout\":\"" <> fields <> "\",") [face "", face subtype]
    Foldable.for_
      [ ("split", "", Layout.Split),
        ("split", "\"Room\"", Layout.Room Nothing),
        ("aftermath", "", Layout.Split),
        ("flip", "", Layout.Flip),
        ("adventure", "\"Adventure\"", Layout.Adventure),
        ("adventure", "\"Omen\"", Layout.Omen),
        ("prepare", "", Layout.Preparation),
        ("transform", "", Layout.Transforming),
        ("modal_dfc", "", Layout.ModalDoubleFaced)
      ]
      (\(named, subtype, layout) -> Spec.assertEqWith s (named <> subtype) (two named subtype) (Right (layout, 2)))
    Spec.assertEq s (read_ "\"layout\":\"meld\",\"meldsWith\":\"Y\"," [face ""]) (Right (Layout.Meld (CardName.MkCardName (Text.pack "Y")), 1))
    Spec.assertEq s (fmap (fmap (\(whole, _, _) -> CardName.unwrap (Face.name whole))) (Common.parse (Text.pack ("{\"melded\":" <> face "" <> "}")) >>= Ingest.melded)) (Right (Just (Text.pack "X")))
    Spec.assertEq s (Common.parse (Text.pack "{\"spellbook\":[\"Y\",\"Z // W\"]}") >>= Ingest.spellbook) (Right (fmap (CardName.MkCardName . Text.pack) ["Y", "Z"]))
    Spec.assertEq s (two "augment" "") (Left (Text.pack "layout: augment"))
    Spec.assertEq s (fmap (fmap Foldable.length) (Common.parse (Text.pack (face "")) >>= Ingest.printedFaces)) (Right (Layout.Normal, 1))

  -- CR 306.5a, CR 310.4a, CR 107.3: a printed loyalty, which may be an X, and
  -- defense.
  Spec.it s "printed reads a supertype MTGJSON lists among the types" $ do
    let line = Common.parse (Text.pack "{\"name\":\"X\",\"manaCost\":null,\"supertypes\":[],\"types\":[\"Poly\",\"Artifact\"],\"subtypes\":[],\"text\":null}") >>= Ingest.printed >>= \(face, _, _) -> Right (Face.typeLine face)
    orb <- Registry.named registry "Orb of Origin"
    Spec.assertEq s (fmap Just line) (either (const (Right Nothing)) (Right . fmap (Face.typeLine . NonEmpty.head . Card.faces)) orb)

  Spec.it s "printed reads a loyalty and a defense" $ do
    let numbers field = Common.parse (Text.pack ("{\"name\":\"X\",\"manaCost\":null,\"supertypes\":[],\"types\":[],\"subtypes\":[],\"text\":null," <> field <> "}")) >>= Ingest.printed >>= \(face, _, _) -> Right (Face.loyalty face, Face.defense face)
    Spec.assertEq s (numbers "\"loyalty\":\"5\"") (Right (Just (Loyalty.Literal 5), Nothing))
    Spec.assertEq s (numbers "\"loyalty\":\"X\"") (Right (Just Loyalty.Variable, Nothing))
    Spec.assertEq s (numbers "\"defense\":\"4\",\"loyalty\":null") (Right (Nothing, Just (Defense.MkDefense 4)))
    Spec.assertEq s (numbers "\"loyalty\":\"*\"") (Right (Just Loyalty.Star, Nothing))
    Spec.assertEq s (numbers "\"loyalty\":\"1d4+1\"") (Left (Text.pack "loyalty: 1d4+1"))

-- A printed keyword as its constructor's name: each word capitalised, then
-- everything but letters dropped ("Jump-start" is JumpStart).
tagOf :: Text.Text -> String
tagOf =
  let capitalise w = case w of
        c : rest -> Char.toUpper c : rest
        [] -> []
   in Foldable.concatMap (filter Char.isAlpha . capitalise . Text.unpack) . Text.split (\x -> Foldable.elem x (" -" :: String))

-- Every tag of the Keyword union whose arm requires nothing but the tag.
bareTags :: Define.Document -> Either Text.Text [String]
bareTags document = case Map.lookup (Name.typeName (Proxy.Proxy :: Proxy.Proxy Keyword.Type.Keyword)) (Define.definitions document) of
  Just (Schema.OneOf arms) -> fmap Maybe.catMaybes . Traversable.for arms $ \arm -> case arm of
    Schema.Object properties required -> case Common.lookupPair "type" properties of
      Just (Schema.Constant tag) -> Right (if required == [Text.pack "type"] then Just (Text.unpack tag) else Nothing)
      _ -> Left (Text.pack "expected an arm's type to be a constant")
    _ -> Left (Text.pack "expected an arm to be an object")
  _ -> Left (Text.pack "expected the Keyword definition to be a oneOf")
