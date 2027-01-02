{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Engine.Subtype's families, Parun.Types.CardType,
-- Parun.Types.ListedSupertype, Parun.Types.AbilityWord and
-- Parun.Types.KeywordAction, and Parun.Engine.RulesText.everyNamed, against the closed lists
-- data/comprehensive-rules.txt names, so a rules update that adds a type, an
-- ability word or a keyword action turns the suite red until the enum has it; and the printed
-- words Parun.Types.ListedSubtype.word and Parun.Oracle.Filter give each
-- type and colour against the same lists, so none ships without its word.
module Parun.SubtypeSpec where

import qualified Data.ByteString as ByteString
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Engine.RulesText as RulesText
import qualified Parun.Engine.Subtype as Subtype.Engine
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Exception as Exception.Extra
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Registry as Registry
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbilityWord as AbilityWord
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.KeywordAction as KeywordAction
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.UnlistedSubtype as UnlistedSubtype

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> n ()
spec s dataRoot = Spec.describe s "Parun.Engine.Subtype" $ do
  Spec.it s "CR 205.2a the card types are exactly CardType" $
    agrees dataRoot s "205.2a" ["The card types are "] (named (enumerate :: [CardType.CardType]))
  Spec.it s "CR 205.4a the supertypes are exactly ListedSupertype" $
    agrees dataRoot s "205.4a" ["The supertypes are "] (named (enumerate :: [ListedSupertype.ListedSupertype]))
  Spec.it s "CR 207.2c the ability words are exactly AbilityWord" $
    agrees dataRoot s "207.2c" ["The ability words are "] (named (enumerate :: [AbilityWord.AbilityWord]))
  Spec.it s "CR 701 the keyword actions are exactly KeywordAction" $ do
    rules <- rulesText dataRoot
    -- "701.22. Scry", past 701.1's prose, CR 701.26 naming two.
    let sections = do
          line <- Text.lines rules
          rest <- Foldable.toList (Text.stripPrefix (Text.pack "701.") line)
          let (number, title) = Text.span Char.isDigit rest
          name <- Foldable.toList (Text.stripPrefix (Text.pack ". ") title)
          if Text.null number || number == Text.pack "1" then [] else Text.Extra.splitOn (' ' :| "and ") name
        listed = Set.fromList (fmap normalise sections)
        enum = named (enumerate :: [KeywordAction.KeywordAction])
    Spec.assertEqWith s "listed by the CR, but no constructor" (Set.toList (Set.difference listed enum)) []
    Spec.assertEqWith s "a constructor, but not listed by the CR" (Set.toList (Set.difference enum listed)) []
  Spec.it s "CR 702 a player choosing a keyword ability may choose every one" $ do
    rules <- rulesText dataRoot
    -- "702.9. Flying", past 702.1's prose, CR 702.145 naming two.
    let listed = Set.fromList $ do
          line <- Text.lines rules
          rest <- Foldable.toList (Text.stripPrefix (Text.pack "702.") line)
          let (number, title) = Text.span Char.isDigit rest
          name <- Foldable.toList (Text.stripPrefix (Text.pack ". ") title)
          if Text.null number || number == Text.pack "1" then [] else fmap normalise (Text.Extra.splitOn (' ' :| "and ") name)
    Spec.assertGtWith s "some are listed" (Set.size listed) 100
    Spec.assertEqWith s "listed by the CR, but not offered" (Set.toList (Set.difference listed (Set.fromList (fmap snd RulesText.everyNamed)))) []
  Spec.it s "CR 205.2a each card type's word is the one the CR prints" $
    printed dataRoot s "205.2a" ["The card types are "] (fmap (Text.toLower . Oracle.Filter.cardTypeWord) enumerate)
  Spec.it s "CR 205.4a each supertype's word is the one the CR prints" $
    printed dataRoot s "205.4a" ["The supertypes are "] (fmap (Text.toLower . Oracle.Filter.supertypeWord . Supertype.Listed) enumerate)
  Spec.it s "CR 105.1 each colour's word is the one the CR prints" $
    printed dataRoot s "105.1." ["There are five colors in the Magic game: "] (fmap (Text.toLower . Oracle.Filter.colorWord) Color.five)
  Foldable.traverse_
    ( \(rule, markers, cardTypes) ->
        Spec.it s ("CR " <> rule <> " the subtypes it lists are exactly those correlatedCardTypes files under " <> show cardTypes) $
          agrees dataRoot s rule markers (named (filter (inFamily cardTypes) enumerate))
    )
    families
  Foldable.traverse_
    ( \(rule, markers, cardTypes) ->
        Spec.it s ("CR " <> rule <> " each subtype's word is the one the list prints") $
          printed dataRoot s rule markers (fmap ListedSubtype.word (filter (inFamily cardTypes) enumerate))
    )
    families
  Spec.it s "a subtype in no CR 205.3 list has its printed word" $
    -- One word to a line, in order, so two branches adding words merge.
    Spec.assertEqWith
      s
      "words"
      (List.sort (fmap UnlistedSubtype.word enumerate))
      ( List.sort
          ( fmap
              Text.pack
              [ "Alicorn",
                "Amsterdam",
                "Armored",
                "Art",
                "Artist",
                "Athlete",
                "Attendee",
                "Autobot",
                "Atlanta",
                "Barnyard",
                "Blind Eternities",
                "Bloomburrow",
                "Booster",
                "Brainiac",
                "Bureaucrat",
                "Cephalid",
                "Chameleon",
                "Chef",
                "Chicago",
                "Chicken",
                "Chorus",
                "City in a Bottle",
                "Clamfolk",
                "Clashablanca",
                "Cloud",
                "Control Point",
                "Cow",
                "Critter",
                "Cyborg",
                "B.O.B.",
                "Deer",
                "Deb",
                "Dungeon",
                "Designer",
                "Die",
                "Donkey",
                "Duck",
                "Human?",
                "Inzerva",
                "Judge",
                "Duskmourn",
                "Elves",
                "Expansion-Symbol",
                "Fan",
                "Fighter",
                "Gorilla",
                "Gunk",
                "Half",
                "Hawk",
                "Hell",
                "Key",
                "Killbot",
                "Koala",
                "Las Vegas",
                "Locus",
                "Luxior",
                "Master",
                "Monopoly",
                "Svega",
                "MagicCon",
                "Mammoth",
                "Naga",
                "Nail",
                "Nautilid",
                "New Capenna",
                "New Coopenna",
                "New York",
                "Note",
                "Omenpath",
                "Penguin",
                "Pigeon",
                "Pony",
                "Quest",
                "Realm",
                "Schoolyard",
                "Secret Mission",
                "Scotsman",
                "Scrap",
                "Secret Lair",
                "Serra's Jace's Realm",
                "Shrimp",
                "Sothera System",
                "Stained Glass",
                "Thunder Junction",
                "Teddy",
                "Tree",
                "Ulamog's",
                "Windmill",
                "Zonian",
                "You"
              ]
          )
      )

-- CR 205.3's subtype lists: the rule, the marker(s) its list follows, and the
-- card types correlatedCardTypes files the family under.
families :: [(String, [String], [CardType.CardType])]
families =
  [ ("205.3g", ["The artifact types are "], [CardType.Artifact]),
    ("205.3h", ["The enchantment types are "], [CardType.Enchantment]),
    ("205.3i", ["The land types are "], [CardType.Land]),
    ("205.3j", ["The planeswalker types are "], [CardType.Planeswalker]),
    ("205.3k", ["The spell types are "], [CardType.Instant, CardType.Sorcery]),
    ("205.3m", ["two words long: ", "one word long: "], [CardType.Creature, CardType.Kindred]),
    ("205.3n", ["The planar types are "], [CardType.Plane]),
    ("205.3p", ["That dungeon type is "], [CardType.Dungeon]),
    ("205.3q", ["That battle type is "], [CardType.Battle])
  ]

-- A subtype whose correlated card types include all of these.
inFamily :: [CardType.CardType] -> ListedSubtype.ListedSubtype -> Bool
inFamily cardTypes = Set.isSubsetOf (Set.fromList cardTypes) . Subtype.Engine.correlatedCardTypes . Subtype.Listed

enumerate :: (Bounded a, Enum a) => [a]
enumerate = [minBound .. maxBound]

named :: (Show a) => [a] -> Set.Set Text.Text
named = Set.fromList . fmap (normalise . Text.pack . show)

-- Compared without case or punctuation, so "Urza’s" is Urzas and "artifact" is
-- Artifact.
normalise :: Text.Text -> Text.Text
normalise = Text.toLower . Text.filter Char.isAlphaNum

agrees :: (Stack.HasCallStack) => DataRoot.DataRoot -> Spec.Spec IO n -> String -> [String] -> Set.Set Text.Text -> IO ()
agrees dataRoot s rule markers enum = do
  rules <- rulesText dataRoot
  let listed = Set.map normalise (listedBy rules rule markers)
  Spec.assertBool s (not (Set.null listed)) ("no list found in CR " <> rule)
  Spec.assertEqWith s "listed by the CR, but no constructor" (Set.toList (Set.difference listed enum)) []
  Spec.assertEqWith s "a constructor, but not listed by the CR" (Set.toList (Set.difference enum listed)) []

-- The words exactly as the CR prints them, Oracle's straight apostrophe for
-- its curly one: "Urza's", "Power-Plant", "Time Lord".
printed :: (Stack.HasCallStack) => DataRoot.DataRoot -> Spec.Spec IO n -> String -> [String] -> [Text.Text] -> IO ()
printed dataRoot s rule markers words' = do
  rules <- rulesText dataRoot
  let listed :: Set.Set Text.Text
      listed = Set.map (Text.Extra.replace (pure '\x2019') (Text.pack "'")) (listedBy rules rule markers)
      enum = Set.fromList words'
  Spec.assertBool s (not (Set.null listed)) ("no list found in CR " <> rule)
  Spec.assertEqWith s "listed by the CR, but no word" (Set.toList (Set.difference listed enum)) []
  Spec.assertEqWith s "a word, but not listed by the CR" (Set.toList (Set.difference enum listed)) []

-- The items after each marker on the rule's line, up to the sentence's full
-- stop, with "(see rule N)" asides dropped.
listedBy :: (Stack.HasCallStack) => Text.Text -> String -> [String] -> Set.Set Text.Text
listedBy rules rule markers =
  let line = Maybe.fromMaybe Text.empty (Foldable.find (Text.isPrefixOf (Text.pack (rule <> " "))) (Text.lines rules))
      items :: (Stack.HasCallStack) => String -> [Text.Text]
      items marker = case Text.Extra.breakOn (Text.pack marker) line of
        (_, rest)
          | Text.null rest -> []
          | otherwise ->
              let body = Text.takeWhile (/= '.') (dropAsides (Text.drop (Foldable.length marker) rest))
               in filter (not . Text.null) (fmap item (Foldable.concatMap (Text.Extra.splitOn (' ' :| "and ")) (Text.Extra.splitOn (pure ',') body)))
      item = stripAnd . Text.strip
      stripAnd x = Maybe.fromMaybe x (Text.stripPrefix (Text.pack "and ") x)
      dropAsides :: (Stack.HasCallStack) => Text.Text -> Text.Text
      dropAsides t = case Text.Extra.breakOn (Text.pack "(") t of
        (before, rest)
          | Text.null rest -> before
          | otherwise -> before <> dropAsides (Text.drop 1 (Text.dropWhile (/= ')') rest))
   in Set.fromList (Foldable.concatMap items markers)

rulesText :: (Stack.HasCallStack) => DataRoot.DataRoot -> IO Text.Text
rulesText dataRoot = do
  let root = Registry.rootIn dataRoot
  bytes <- ByteString.readFile (root <> "/../comprehensive-rules.txt")
  either (Exception.Extra.throw . userError . Text.unpack) pure (Encoding.Extra.decodeUtf8 bytes)
