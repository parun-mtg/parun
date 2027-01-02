{-# LANGUAGE Safe #-}

-- Filters (Parun.Types.Filter) as the noun phrases Oracle text describes
-- objects with: "nonblack creature", "creatures without flying", "artifact or
-- enchantment".
module Parun.Oracle.Filter where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Types.AbilityTrait as AbilityTrait
import qualified Parun.Types.AloneAmong as AloneAmong
import qualified Parun.Types.Anchor as Anchor
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChoiceOrdinal as ChoiceOrdinal
import qualified Parun.Types.ChoiceReading as ChoiceReading
import qualified Parun.Types.Color as Color
import qualified Parun.Types.Comparison as Comparison
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.DifferentIn as DifferentIn
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Measure as Measure
import qualified Parun.Types.Measures as Measures
import qualified Parun.Types.Operand as Operand
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.Trait as Trait
import qualified Parun.Types.UnlistedSupertype as UnlistedSupertype
import qualified Parun.Types.Zone as Zone

-- | A description in three parts, in the order English puts them: words
-- before the noun ("tapped", "nonblack"), the noun ("creature"), and words
-- after it ("with flying", "you control"). Conjoined filters merge part by
-- part.
data Phrase = MkPhrase
  { adjectives :: [Qualifier],
    nouns :: [Noun],
    qualifiers :: [Qualifier]
  }
  deriving (Eq, Ord, Show)

-- | A noun in both numbers. A disjunction of whole phrases ("land or nonblack
-- creature") has no plural Oracle text uses, so answers none.
data Noun = MkNoun
  { singular :: Text.Text,
    plural :: Maybe Text.Text
  }
  deriving (Eq, Ord, Show)

-- | Words before or after the noun, which agree with it in number: "a
-- creature you control" and "creatures you control" agree, "a creature an
-- opponent controls" and "creatures your opponents control" do not.
data Qualifier = MkQualifier
  { one :: Text.Text,
    many :: Text.Text
  }
  deriving (Eq, Ord, Show)

-- | Grammatical number.
data Number
  = Singular
  | Plural
  deriving (Eq, Show)

-- | The phrase a filter describes, or none for one this cannot describe.
phrase :: Filter.Filter k -> (k -> [Text.Text]) -> [Phrase]
phrase = phraseJoining Plain

-- | Whether a filter is a supertype or its absence: the adjective Oracle text
-- puts before "permanent that's" (Bounty Agent), where other conjuncts
-- qualify the type list's last word ("another creature or artifact you
-- control").
isSupertypeFilter :: Filter.Filter k -> Bool
isSupertypeFilter f = case f of
  Filter.HasSupertype _ -> True
  Filter.Not (Filter.HasSupertype _) -> True
  _ -> False

-- | Whether a filter is a disjunction.
isDisjunction :: Filter.Filter k -> Bool
isDisjunction f = case f of
  Filter.Or _ -> True
  _ -> False

-- | Whether a filter excludes the object a slot names.
unbound :: Filter.Filter k -> Bool
unbound f = case f of
  Filter.Not (Filter.IsBound _) -> True
  _ -> False

-- | How a disjunction of whole phrases joins its nouns, in the singular and
-- the plural.
data Joining
  = -- | "artifact or enchantment", "creatures and lands" (Devastation).
    Plain
  | -- | "each artifact creature and/or Vehicle" (Iron Spider, Stark Upgrade),
    -- "two artifacts and/or creatures" (Adaptive Gemguard), where one object
    -- may be both.
    Inclusive
  | -- | "each creature and planeswalker your opponents control" (Fulminous
    -- Forte): singular nouns joined with "and", qualified in the plural.
    Conjoined
  deriving (Eq, Show)

-- | 'phrase', joining a disjunction's nouns as given.
phraseJoining :: Joining -> Filter.Filter k -> (k -> [Text.Text]) -> [Phrase]
phraseJoining joining f named = case f of
  -- Another of the mode's objects than two slots name: "a third
  -- target creature" (Raven's Run).
  Filter.And fs
    | [_, _] <- filter unbound fs -> do
        parts <- traverse (\g -> phraseJoining joining g named) (filter (not . unbound) fs)
        pure (Foldable.foldl' merge (adjective (Text.pack "third")) parts)
  -- A type list qualifying the whole phrase, not its last word: "legendary
  -- permanent that's an artifact, creature, or enchantment" (Bounty Agent).
  Filter.And fs
    | ([Filter.Or ts], rest@(_ : _)) <- List.partition isDisjunction fs,
      Just types@(_ : _ : _) <- traverse cardTypeOf ts,
      Nothing <- permanentCard (Set.fromList types),
      Just (initNames, lastName) <- List.unsnoc (fmap (cardType Singular) types),
      Foldable.all isSupertypeFilter rest -> do
        parts <- traverse (\g -> phraseJoining joining g named) rest
        let article = if Text.isInfixOf (Text.take 1 (Text.concat (take 1 (initNames <> [lastName])))) (Text.pack "aeiou") then "an " else "a "
            listed = Text.intercalate (Text.pack ", ") initNames <> Text.pack ", or " <> lastName
        pure (Foldable.foldl' merge (noun (Text.pack "permanent") (Just (Text.pack "permanents"))) (parts <> [qualifier (Text.pack "that's " <> Text.pack article <> listed) (Text.pack "that are " <> listed)]))
  -- The permanents of a name, on the battlefield alone: "permanents named
  -- Wirefly" (Wirefly Hive). Qualifying any other filter by name is not
  -- spelled out here.
  Filter.And [Filter.HasName n, Filter.IsInZone Zone.Battlefield] -> [qualifier (Text.pack "named " <> CardName.unwrap n) (Text.pack "named " <> CardName.unwrap n)]
  Filter.And fs -> do
    parts <- traverse (\g -> phraseJoining joining g named) fs
    pure (Foldable.foldl' merge empty parts)
  Filter.Or fs
    | outlaw fs -> [noun (Text.pack "outlaw") (Just (Text.pack "outlaws"))]
    | historic fs -> [adjective (Text.pack "historic")]
    | Just ts <- traverse cardTypeOf fs, Just p <- permanentCard (Set.fromList ts) -> [p]
    -- Two subtypes of one word, said once (Swarm of Locus).
    | first@(Filter.HasSubtype s) : rest@(_ : _) <- fs, Foldable.all ((== Just (Subtype.subtypeWord s)) . fmap Subtype.subtypeWord . subtypeOf) rest -> phraseJoining joining first named
    -- Free: the five names listed (Spoils of Victory) or "a basic land type"
    -- (Perilous Forays).
    | otherwise ->
        (qualifier (Text.pack "with a basic land type") (Text.pack "with basic land types") <$ Monad.guard (basicLandType fs))
          <> (disjunction joining =<< traverse (\g -> phraseJoining joining g named) fs)
  Filter.HasCardType t -> [noun (cardType Singular t) (Just (cardType Plural t))]
  Filter.HasSubtype s -> do
    name <- subtype s
    [noun name (Just (pluralOf name))]
  Filter.HasColor c -> [adjective (color c)]
  Filter.HasSupertype s -> [adjective (supertype s)]
  Filter.Not (Filter.HasColor c) -> [adjective (Text.pack "non" <> color c)]
  Filter.Not (Filter.HasCardType t) -> [adjective (Text.pack "non" <> cardType Singular t)]
  -- Free: "nonlegendary" (Cytoshape) or "that aren't legendary" (Urza's
  -- Ruinous Blast).
  Filter.Not (Filter.HasSupertype s) -> [adjective (Text.pack "non" <> supertype s), qualifier (Text.pack "that isn't " <> supertype s) (Text.pack "that aren't " <> supertype s)]
  Filter.Not (Filter.Or fs) | outlaw fs -> [adjective (Text.pack "non-outlaw")]
  Filter.Not (Filter.Or fs) | historic fs -> [qualifier (Text.pack "that's not historic") (Text.pack "that aren't historic")]
  Filter.Not (Filter.HasSubtype s) -> do
    name <- subtype s
    [adjective (Text.pack "non-" <> name)]
  Filter.HasKeyword k -> do
    word <- named k
    [qualifier (Text.pack "with " <> Text.toLower word) (Text.pack "with " <> Text.toLower word)]
  -- Tallowisp's "Aura card with enchant creature".
  Filter.HasEnchant t -> [qualifier (Text.pack "with enchant " <> cardType Singular t) (Text.pack "with enchant " <> cardType Singular t)]
  Filter.Not (Filter.HasKeyword k) -> do
    word <- named k
    [qualifier (Text.pack "without " <> Text.toLower word) (Text.pack "without " <> Text.toLower word)]
  -- Ruxa, Patient Professor.
  Filter.Not (Filter.HasAbility Nothing) -> [qualifier (Text.pack "with no abilities") (Text.pack "with no abilities")]
  Filter.HasAbility (Just AbilityTrait.IsManaAbility) -> [qualifier (Text.pack "with a mana ability") (Text.pack "with mana abilities")]
  Filter.Not Filter.IsSource -> [adjective (Text.pack "other")]
  -- Another of the mode's objects than the one a slot names (Fall of the
  -- Hammer).
  Filter.Not (Filter.IsBound _) -> [adjective (Text.pack "other")]
  Filter.Not Filter.IsToken -> [adjective (Text.pack "nontoken")]
  -- Permanents are on the battlefield (CR 109.2): "all tokens" (Aether Snap).
  Filter.IsInZone Zone.Battlefield -> [MkPhrase [] [] []]
  -- After any card type: "artifact tokens", "target creature token" (CR 111.1).
  Filter.IsToken -> [noun (Text.pack "token") (Just (Text.pack "tokens"))]
  -- Free: "enchanted creatures you control" (A Tale for the Ages) or
  -- "creatures you control that are enchanted" (Fencer's Magemark).
  Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura)) -> [adjective (Text.pack "enchanted"), qualifier (Text.pack "that's enchanted") (Text.pack "that are enchanted")]
  -- Free: "equipped creatures you control" (Blacksmith's Talent) or "creatures
  -- you control that are equipped" (Hexgold Hoverwings).
  Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)) -> [adjective (Text.pack "equipped"), qualifier (Text.pack "that's equipped") (Text.pack "that are equipped")]
  -- Second Guess's "spell that's the second spell cast this turn".
  Filter.Measures (Measures.MkMeasures Measure.CastOrdinal Comparison.Exactly (Operand.Literal n)) -> do
    nth <- Prose.ordinal n
    [qualifier (Text.pack "that's the " <> nth <> Text.pack " spell cast this turn") (Text.pack "that are the " <> nth <> Text.pack " spell cast this turn")]
  -- Ulamog's Dreadsire's "permanent with mana value 1 or greater".
  Filter.Measures (Measures.MkMeasures Measure.ManaValue Comparison.AtLeast (Operand.Literal n)) ->
    let words_ = Text.pack ("with mana value " <> show n <> " or greater") in [qualifier words_ words_]
  Filter.IsTapped -> [adjective (Text.pack "tapped")]
  Filter.IsGoaded -> [adjective (Text.pack "goaded")]
  Filter.Not Filter.IsTapped -> [adjective (Text.pack "untapped")]
  Filter.IsAttacking Nothing -> [adjective (Text.pack "attacking")]
  Filter.IsAttacking (Just AloneAmong.EveryAttacker) -> [qualifier (Text.pack "that's attacking alone") (Text.pack "that are attacking alone")]
  Filter.IsBlocking Nothing -> [adjective (Text.pack "blocking")]
  -- Halls of Mist's "creatures that attacked during their controller's last turn".
  Filter.AttackedInControllersLastTurn -> [qualifier (Text.pack "that attacked during its controller's last turn") (Text.pack "that attacked during their controller's last turn")]
  -- Sisters of Stone Death Avatar's "that's blocking a creature you control".
  Filter.IsBlocking (Just g) -> do
    nested <- phraseJoining joining g named
    attacker <- describe Singular (MkNoun (Text.pack "creature") (Just (Text.pack "creatures"))) nested
    let blocked = Text.unwords [Text.pack "blocking", Prose.article attacker, attacker]
    [qualifier (Text.pack "that's " <> blocked) (Text.pack "that are " <> blocked)]
  Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You) -> [qualifier (Text.pack "you control") (Text.pack "you control")]
  Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.Opponent) -> [MkPhrase [] [] [opponentControls]]
  Filter.Not (Filter.HeldBy Holder.Controller (ControllerRelation.Related PlayerRelation.You)) -> [qualifier (Text.pack "you don't control") (Text.pack "you don't control")]
  -- What the source chose as it entered (CR 607.2d).
  Filter.HasChosenColor Nothing -> [qualifier (Text.pack "of the chosen color") (Text.pack "of the chosen color")]
  Filter.HasChosenSubtype (ChoiceReading.At ChoiceOrdinal.First) -> [qualifier (Text.pack "of the chosen type") (Text.pack "of the chosen type")]
  Filter.HasChosenCardType ChoiceOrdinal.First -> [qualifier (Text.pack "of the chosen type") (Text.pack "of the chosen type")]
  Filter.IsPlayer (ControllerRelation.Related PlayerRelation.Opponent) -> [noun (Text.pack "opponent") (Just (Text.pack "opponents"))]
  Filter.IsPlayer (ControllerRelation.Related PlayerRelation.AnyPlayer) -> [noun (Text.pack "player") (Just (Text.pack "players"))]
  _ -> []

-- | The phrase in the given number, with the noun the context supplies when
-- the filter names none: a filter over permanents that says only "nonblack"
-- describes a nonblack permanent. Of several nouns the kinds of object (card
-- types, "spell") stand last, then "token", and only the last is plural:
-- "Sliver creatures", "artifact creatures", "creature spells", "artifact
-- tokens".
describe :: Number -> Noun -> Phrase -> [Text.Text]
describe number fallback p = do
  let chosen = case nouns p of
        [] -> [fallback]
        ns -> ns
      (tokens, others) = List.partition ((== Text.pack "token") . singular) chosen
      (typed, named) = List.partition kind others
  headword <- case (number, named <> typed <> tokens) of
    (Singular, ns) -> [Text.unwords (fmap singular ns)]
    (Plural, ns) -> case List.unsnoc ns of
      Just (front, final) -> Maybe.maybeToList (fmap (\many' -> Text.unwords (fmap singular front <> [many'])) (plural final))
      Nothing -> []
  before <- adjectiveText number (adjectives p)
  after <- traverse (agreeing number) (qualifiers p)
  pure (Text.unwords (filter (not . Text.null) (before <> [headword] <> after)))

-- | Whether the noun names a kind of object (a card type, "spell", "source")
-- rather than a subtype.
kind :: Noun -> Bool
kind n = Foldable.elem (singular n) (fmap Text.pack ["spell", "source", "permanent", "card"] <> fmap (cardType Singular) [minBound .. maxBound])

-- | A qualifier's wordings in the given number.
agreeing :: Number -> Qualifier -> [Text.Text]
agreeing number q = case number of
  Singular -> [one q]
  Plural -> [many q]

-- | Adjectives as Oracle text strings them: "other" first ("other white
-- creatures"), and "non-" ones separated by commas ("nonartifact, nonblack"),
-- with the type ones first, as Terror prints them. Free: the "non-" ones
-- after the others ("attacking nonwhite") or before them ("nonwhite
-- attacking", Exile).
adjectiveText :: Number -> [Qualifier] -> [[Text.Text]]
adjectiveText number qs = do
  as <- traverse (agreeing number) qs
  let (negated, plain) = List.partition (Text.isPrefixOf (Text.pack "non")) as
      ordered = List.sortOn (\a -> Foldable.elem (Text.drop 3 a) (fmap color Color.five)) negated
      plain' = List.sortOn (/= Text.pack "other") plain
      negated' = Monad.guard (not (Foldable.null ordered)) *> [Text.intercalate (Text.pack ", ") ordered]
  [plain' <> negated'] <> (Monad.guard (not (Foldable.null plain') && not (Foldable.null negated') && Foldable.notElem (Text.pack "other") plain') *> [negated' <> plain'])

empty :: Phrase
empty = MkPhrase [] [] []

merge :: Phrase -> Phrase -> Phrase
merge a b = MkPhrase (adjectives a <> adjectives b) (nouns a <> nouns b) (qualifiers a <> qualifiers b)

noun :: Text.Text -> Maybe Text.Text -> Phrase
noun s p = MkPhrase [] [MkNoun s p] []

adjective :: Text.Text -> Phrase
adjective a = MkPhrase [MkQualifier a a] [] []

-- | "an opponent controls", "your opponents control": the one qualifier
-- whose number a count overrides ('counted').
opponentControls :: Qualifier
opponentControls = MkQualifier (Text.pack "an opponent controls") (Text.pack "your opponents control")

-- | A phrase as a count reads it, singular after "for each": "for each tapped
-- land your opponents control" (Mana Geyser), never "an opponent controls".
counted :: Phrase -> Phrase
counted p =
  let theirs q
        | q == opponentControls = MkQualifier (many q) (many q)
        | otherwise = q
   in p {qualifiers = fmap theirs (qualifiers p)}

qualifier :: Text.Text -> Text.Text -> Phrase
qualifier o m = MkPhrase [] [] [MkQualifier o m]

-- | What keeps a group apart, as words after its noun: "with different names"
-- (CR 201.2b, Behold the Sinister Six!, Transmutation Font), "with different
-- mana values" (Long Rest), "with different controllers" (Cloud's Limit Break),
-- "that share no creature types" (Rivals' Duel).
apart :: DifferentIn.DifferentIn -> Qualifier
apart axis =
  let words_ = Text.pack $ case axis of
        DifferentIn.Names -> "with different names"
        DifferentIn.Powers -> "with different powers"
        DifferentIn.ManaValues -> "with different mana values"
        DifferentIn.Toughnesses -> "with different toughnesses"
        DifferentIn.CardTypes -> "with different card types"
        DifferentIn.CreatureTypes -> "that share no creature types"
        DifferentIn.Controllers -> "with different controllers"
   in MkQualifier words_ words_

-- | The card type a filter names, if that is all it names.
cardTypeOf :: Filter.Filter k -> Maybe CardType.CardType
cardTypeOf f = case f of
  Filter.HasCardType t -> Just t
  _ -> Nothing

-- | Whether a disjunction names every outlaw creature type, CR 700.12's
-- "outlaw".
outlaw :: [Filter.Filter k] -> Bool
outlaw fs = fmap Set.fromList (traverse subtypeOf fs) == Just (Set.fromList outlaws)

-- | CR 700.12's "outlaw".
outlawFilter :: Filter.Filter k
outlawFilter = Filter.Or (fmap Filter.HasSubtype outlaws)

outlaws :: [Subtype.Subtype]
outlaws = [Subtype.Listed ListedSubtype.Assassin, Subtype.Listed ListedSubtype.Mercenary, Subtype.Listed ListedSubtype.Pirate, Subtype.Listed ListedSubtype.Rogue, Subtype.Listed ListedSubtype.Warlock]

-- | CR 700.8's creature types, which Alchemy's "party card" is one of. No card
-- lists them in this order, so that a list written out is not taken for the word.
partyFilter :: Filter.Filter k
partyFilter = Filter.Or (fmap Filter.HasSubtype [Subtype.Listed ListedSubtype.Wizard, Subtype.Listed ListedSubtype.Warrior, Subtype.Listed ListedSubtype.Rogue, Subtype.Listed ListedSubtype.Cleric])

-- | CR 700.6's "historic": legendary, artifact or Saga.
historicFilter :: Filter.Filter k
historicFilter = Filter.Or [Filter.HasCardType CardType.Artifact, Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary), Filter.HasSubtype (Subtype.Listed ListedSubtype.Saga)]

-- | CR 700.9's "modified": with a counter, an Equipment, or an Aura its
-- controller controls.
modifiedFilter :: Filter.Filter k
modifiedFilter = Filter.Or [Filter.HasCountersOfAnyKind, Filter.HasAttached (Filter.HasSubtype (Subtype.Listed ListedSubtype.Equipment)), Filter.HasAttached (Filter.And [Filter.HasSubtype (Subtype.Listed ListedSubtype.Aura), Filter.Shares Trait.Controller Anchor.Host])]

-- | Whether a disjunction is 'historicFilter', in any order.
historic :: [Filter.Filter k] -> Bool
historic fs =
  let isArtifact f = case f of
        Filter.HasCardType CardType.Artifact -> True
        _ -> False
      isLegendary f = case f of
        Filter.HasSupertype (Supertype.Listed ListedSupertype.Legendary) -> True
        _ -> False
      isSaga f = case f of
        Filter.HasSubtype (Subtype.Listed ListedSubtype.Saga) -> True
        _ -> False
   in Foldable.length fs == 3 && Foldable.all (\p -> Foldable.any p fs) [isArtifact, isLegendary, isSaga]

-- | Whether a disjunction names every basic land type, CR 305.6's "a basic
-- land type" (Perilous Forays).
basicLandType :: [Filter.Filter k] -> Bool
basicLandType fs = fmap Set.fromList (traverse subtypeOf fs) == Just (Set.fromList [Subtype.Listed ListedSubtype.Plains, Subtype.Listed ListedSubtype.Island, Subtype.Listed ListedSubtype.Swamp, Subtype.Listed ListedSubtype.Mountain, Subtype.Listed ListedSubtype.Forest])

-- | The subtype a filter names, if that is all it names.
subtypeOf :: Filter.Filter k -> Maybe Subtype.Subtype
subtypeOf f = case f of
  Filter.HasSubtype s -> Just s
  _ -> Nothing

-- | A disjunction of every permanent type as CR 110.4a names it,
-- "permanent". All but land is not "nonland permanent": it admits an
-- artifact land, so "nonland" conjoins @Not (HasCardType Land)@.
permanentCard :: Set.Set CardType.CardType -> Maybe Phrase
permanentCard ts
  | ts == Set.fromList [CardType.Artifact, CardType.Battle, CardType.Creature, CardType.Enchantment, CardType.Land, CardType.Planeswalker] = Just (noun (Text.pack "permanent") (Just (Text.pack "permanents")))
  | otherwise = Nothing

-- | Disjoined phrases. Adjectives alone join into one ("attacking or
-- blocking"), colours with "and/or" in the plural, since one object may have
-- both (Ignite Disorder). Whole phrases join into one noun ("artifact or
-- enchantment"), whose plural is written with "and" ("all creatures and lands",
-- Devastation) where the nouns are bare, and not at all otherwise. 'Inclusive'
-- joins both numbers with "and/or", 'Conjoined' with "and".
disjunction :: Joining -> [Phrase] -> [Phrase]
disjunction joining ps
  | Foldable.length ps < 2 = []
  | Foldable.all (\p -> Foldable.null (nouns p) && Foldable.null (qualifiers p) && Foldable.length (adjectives p) == 1) ps = do
      let adjs = Foldable.concatMap adjectives ps
          colours = Foldable.all (\q -> Foldable.elem (one q) (fmap color Color.five)) adjs
          conjunction = if colours then "and/or" else "or"
          -- Free for colours: where "and/or" is wanted ('Inclusive') the singular reads it too
          -- ("each white and/or blue creature", Evaporate).
          ones = Prose.listing (if colours && joining == Inclusive then "and/or" else "or") (fmap one adjs)
          manys = Prose.listing conjunction (fmap many adjs)
      -- Free for colours: "creature or planeswalker that's black or red"
      -- (Devout Decree); and for attacking or blocking: "black or red
      -- creature that's attacking or blocking" (Surge of Righteousness).
      MkPhrase [MkQualifier ones manys] [] []
        : ( do
              Monad.guard (colours || fmap one adjs == [Text.pack "attacking", Text.pack "blocking"])
              [qualifier (Text.pack "that's " <> ones) (Text.pack "that are " <> manys)]
          )
  | not (Foldable.any (Foldable.null . nouns) ps) = do
      let (one', many') = case joining of
            Plain -> ("or", "and")
            Inclusive -> ("and/or", "and/or")
            Conjoined -> ("and", "and")
      singulars <- traverse (describe Singular (MkNoun Text.empty Nothing)) ps
      -- Adjectives alone keep the plural unambiguous: "artifact creatures and
      -- black creatures" (Purge), where "creatures you control and
      -- planeswalkers" would attach its qualifier to the last noun only.
      let bare p = Foldable.null (qualifiers p)
          plurals = traverse (Maybe.listToMaybe . describe Plural (MkNoun Text.empty Nothing)) ps
      [noun (Prose.listing one' singulars) (Monad.mfilter (const (Foldable.all bare ps)) (fmap (Prose.listing many') plurals))]
  | otherwise = []

-- | A card type's name, in lower case as rules text uses it.
cardType :: Number -> CardType.CardType -> Text.Text
cardType number t =
  let name = Text.toLower (cardTypeWord t)
   in case number of
        Singular -> name
        Plural -> pluralOf name

-- | CR 205.2a: a card type's word as a type line prints it.
cardTypeWord :: CardType.CardType -> Text.Text
cardTypeWord t = Text.pack $ case t of
  CardType.Artifact -> "Artifact"
  CardType.Battle -> "Battle"
  CardType.Conspiracy -> "Conspiracy"
  CardType.Creature -> "Creature"
  CardType.Dungeon -> "Dungeon"
  CardType.Enchantment -> "Enchantment"
  CardType.Instant -> "Instant"
  CardType.Kindred -> "Kindred"
  CardType.Land -> "Land"
  CardType.Phenomenon -> "Phenomenon"
  CardType.Plane -> "Plane"
  CardType.Planeswalker -> "Planeswalker"
  CardType.Scheme -> "Scheme"
  CardType.Sorcery -> "Sorcery"
  CardType.Vanguard -> "Vanguard"

-- | Colours in the order a mana cost writes them: the one turn of the colour
-- wheel (white, blue, black, red, green) spanning the fewest steps, "green
-- and white" but "white and black". A set no one turn spans most tightly is
-- not ordered here.
colorOrder :: [Color.Color] -> Maybe [Color.Color]
colorOrder cs =
  let wheel = List.sort cs
      place c = Maybe.fromMaybe 0 (List.elemIndex c Color.five)
      turns = fmap (\i -> drop i wheel <> take i wheel) [0 .. Foldable.length wheel - 1]
      span' turn = case (turn, reverse turn) of
        (first : _, final : _) -> mod (place final - place first) 5
        _ -> 0
   in case filter ((== Foldable.minimum (fmap span' turns)) . span') turns of
        [turn] -> Just turn
        [] -> Just []
        _ -> Nothing

-- | A colour's name, as an adjective.
color :: Color.Color -> Text.Text
color = Text.toLower . colorWord

-- | CR 105.1: a colour's name, capitalised.
colorWord :: Color.Color -> Text.Text
colorWord c = Text.pack $ case c of
  Color.White -> "White"
  Color.Blue -> "Blue"
  Color.Black -> "Black"
  Color.Red -> "Red"
  Color.Green -> "Green"
  Color.Gold -> "Gold"
  Color.Pink -> "Pink"

-- | A supertype's name, as an adjective.
supertype :: Supertype.Supertype -> Text.Text
supertype = Text.toLower . supertypeWord

-- | CR 205.4a: a supertype's word as a type line prints it.
supertypeWord :: Supertype.Supertype -> Text.Text
supertypeWord s = Text.pack $ case s of
  Supertype.Listed ListedSupertype.Basic -> "Basic"
  Supertype.Unlisted UnlistedSupertype.Continuous -> "Continuous"
  Supertype.Unlisted UnlistedSupertype.Host -> "Host"
  Supertype.Listed ListedSupertype.Legendary -> "Legendary"
  Supertype.Unlisted UnlistedSupertype.Mono -> "Mono"
  Supertype.Listed ListedSupertype.Ongoing -> "Ongoing"
  Supertype.Unlisted UnlistedSupertype.Poly -> "Poly"
  Supertype.Listed ListedSupertype.Snow -> "Snow"
  Supertype.Listed ListedSupertype.World -> "World"

-- | A subtype's name as a type line prints it (CR 205.3).
subtype :: Subtype.Subtype -> [Text.Text]
subtype s = [Subtype.subtypeWord s]

-- | An English plural.
pluralOf :: Text.Text -> Text.Text
pluralOf word =
  let irregular = [("Plains", "Plains"), ("Elf", "Elves"), ("Hero", "Heroes"), ("Merfolk", "Merfolk"), ("Kithkin", "Kithkin"), ("Myr", "Myr"), ("Kavu", "Kavu"), ("Elk", "Elk"), ("Aetherborn", "Aetherborn"), ("Eldrazi", "Eldrazi"), ("Fish", "Fish"), ("Treefolk", "Treefolk"), ("Dwarf", "Dwarves"), ("Wolf", "Wolves"), ("Werewolf", "Werewolves"), ("Mouse", "Mice"), ("Fungus", "Fungi"), ("Ox", "Oxen"), ("Pegasus", "Pegasi"), ("Thief", "Thieves"), ("Spacecraft", "Spacecraft"), ("Equipment", "Equipment"), ("Arcane", "Arcane")]
      ends suffix = Text.isSuffixOf (Text.pack suffix) word
   in case lookup (Text.unpack word) irregular of
        Just p -> Text.pack p
        Nothing
          | ends "y" && not (Foldable.any ends ["ay", "ey", "oy", "uy"]) -> Text.dropEnd 1 word <> Text.pack "ies"
          | Foldable.any ends ["s", "x", "ch", "sh"] -> word <> Text.pack "es"
          | otherwise -> word <> Text.pack "s"
