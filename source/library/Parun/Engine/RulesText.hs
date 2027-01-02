{-# LANGUAGE Safe #-}

-- | What a card's rules text says, read as words: CR 207.1's text box, for the
-- few cards that ask about it. Pure text, no game state.
module Parun.Engine.RulesText where

import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Engine.Keyword as Keyword
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Types.AbilityKind as AbilityKind
import qualified Parun.Types.AbilityWord as AbilityWord
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Keyword as Keyword.Type
import qualified Parun.Types.KeywordAction as KeywordAction
import qualified Parun.Types.KeywordFamily as KeywordFamily
import qualified Parun.Types.ProjectedCharacteristics as PC
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TextWord as TextWord

-- | CR 207.1: the text a face prints, reminder text and all. A token's
-- definition prints none, so its text is its keywords in a list (CR 111.3),
-- "Flying, haste".
--
-- Not implemented: the words of a token's other abilities, of a keyword's
-- parameters there, and of an ability a copy exception adds (#17043).
ofFace :: Face.Face card -> Text.Text
ofFace face =
  let spaced keyword = foldMap (\c -> Text.pack (if Char.isUpper c then [' ', Char.toLower c] else [c])) (Text.unpack (constructorOf keyword))
      capitalised t = Text.toUpper (Text.take 1 t) <> Text.drop 1 t
      listed = capitalised (Text.intercalate (Text.pack ", ") (fmap (Text.strip . spaced) (Map.keys (Face.keywords face))))
   in Maybe.fromMaybe listed (Face.oracleText face)

-- | CR 702.1: a keyword's constructor, or its family's where it has one.
constructorOf :: Keyword.Type.Keyword -> Text.Text
constructorOf keyword = Text.takeWhile Char.isAlphaNum (Text.pack (maybe (show keyword) show (Keyword.familyOf keyword)))

-- | Whether the text has this whole word or phrase, in either case.
hasWord :: Text.Text -> Text.Text -> Bool
hasWord word text =
  let lowered = Text.toLower text
   in Text.Extra.replaceWord (Text.toLower word) Text.empty lowered /= lowered

-- | How many capital letters the text has. A symbol is no letter, in braces
-- (CR 107.4) or not: a chapter symbol (CR 107.15) or a level symbol (CR 107.8).
--
-- (docs/decisions/which-letters-of-a-rules-text-are-capital-letters.md)
capitalLetters :: Text.Text -> Int
capitalLetters text =
  let unbraced t = case Text.Extra.splitOn (pure '{') t of
        [] -> Text.empty
        before : rest -> before <> foldMap (Text.drop 1 . Text.dropWhile (/= '}')) rest
      chapters = Foldable.all (\n -> not (Text.null n) && Text.all (\c -> Foldable.elem c ("IVX" :: String)) n) . Text.Extra.splitOn (',' :| " ")
      unmarked line
        | Text.isPrefixOf (Text.pack "LEVEL ") line = Text.empty
        | (heading, rest) <- Text.Extra.breakOn dash line, not (Text.null rest), chapters heading = rest
        | otherwise = line
   in Foldable.sum (fmap (Text.length . Text.filter Char.isUpper . unbraced . unmarked) (Text.lines text))

-- | What stands between a heading and the text it heads.
dash :: Text.Text
dash = Text.pack " \8212 "

-- | CR 612.1: the text with each word swapped for the one it is paired with,
-- its plural in "s" too, whether or not it opens with a capital.
reworded :: [(TextWord.TextWord, TextWord.TextWord)] -> Text.Text -> Text.Text
reworded pairs text =
  let wordOf word = case word of
        TextWord.ColorWord color -> Text.toLower (Text.pack (show color))
        TextWord.SubtypeWord subtype -> Subtype.subtypeWord subtype
        TextWord.CardTypeWord cardType -> Text.toLower (Text.pack (show cardType))
      capitalised t = Text.toUpper (Text.take 1 t) <> Text.drop 1 t
      plural t = t <> Text.singleton 's'
      forms word = do number <- [id, plural]; cased <- [id, capitalised]; pure (cased (number word))
      -- Each once: a subtype's word is capitalised already, and a second pass
      -- would meet Plant again in Power-Plant.
      swap t (from, to) = Foldable.foldl' (\u (old, new) -> Text.Extra.replaceWord old new u) t (ListUtils.nubOrd (zip (forms (wordOf from)) (forms (wordOf to))))
   in if Text.null text then text else Foldable.foldl' swap text pairs

-- | CR 702.1: the names of these keyword abilities, whatever their cost or
-- number, as 'namesIn' writes one. "Partner with" and "partner--[text]" are
-- partner (CR 702.124a), and a class level (CR 717.2) has no name.
--
-- (docs/decisions/what-is-a-keyword-or-an-ability-word-to-a-card-that-asks.md)
keywordNames :: Map.Map Keyword.Type.Keyword Natural.Natural -> Set.Set Text.Text
keywordNames =
  let name keyword = case Keyword.familyOf keyword of
        Just KeywordFamily.ClassLevel -> Nothing
        Just KeywordFamily.PartnerText -> Just (Text.pack "partner")
        Just KeywordFamily.PartnerWith -> Just (Text.pack "partner")
        _ -> Just (Text.Extra.headingKey (constructorOf keyword))
   in Set.fromList . Maybe.mapMaybe name . Map.keys

-- | CR 207.2c / 701: 'namesIn' of an object's text, which a loss of its
-- abilities (CR 305.7, 613.1f) leaves none.
textNames :: PC.ProjectedCharacteristics -> Set.Set Text.Text
textNames pc =
  if PC.lostRulesText pc || Set.member AbilityKind.NonManaAbility (PC.lostAbilities pc)
    then Set.empty
    else namesIn (PC.names pc) (PC.oracleText pc)

-- | CR 207.2c / 701: the ability words heading this text's lines, the keywords
-- that head an ability as one does, and the keyword actions it names, for an
-- object of these names. Each is its letters in lowercase.
--
-- (docs/decisions/what-is-a-keyword-or-an-ability-word-to-a-card-that-asks.md)
namesIn :: Set.Set CardName.CardName -> Text.Text -> Set.Set Text.Text
namesIn names text =
  let -- Its own name is no action: "Fight Rigging". One word may be both:
      -- "Exile target creature", Exile.
      calls = filter ((> 1) . Foldable.length . Text.words) (foldMap (\name -> let full = CardName.unwrap name in [full, Text.takeWhile (/= ',') full]) names)
      unnamed t = Foldable.foldl' (\u call -> Text.Extra.replaceWord call (Text.singleton '~') u) t calls
      unbulleted line = Maybe.fromMaybe line (Text.stripPrefix (Text.pack "\8226 ") line)
      -- A heading is an ability word, a flavor word (CR 207.2d) or a symbol, so
      -- an action in one is not named by the text.
      headed line =
        let (heading, rest) = Text.Extra.breakOn dash line
         in if Text.null rest || Text.any (\c -> Foldable.elem c (".,:;(\"{" :: String)) heading then (Nothing, line) else (Just (Text.Extra.headingKey (if heading == Text.pack "\8734" then Text.pack "infinity" else heading)), Text.drop (Text.length dash) rest)
      lines_ = fmap (headed . unbulleted) (Text.lines (unnamed (Text.Extra.withoutReminders text)))
   in Set.union
        (Set.intersection headings (Set.fromList (Maybe.mapMaybe fst lines_)))
        (Set.map (Text.Extra.headingKey . Text.pack . show) (foldMap (actionsIn . snd) lines_))

-- | CR 207.2c's ability words, and the keywords written as a heading and so on
-- no object's list of them (CR 702).
headings :: Set.Set Text.Text
headings = Set.fromList (fmap Text.Extra.headingKey (abilityWords <> headingKeywords))

-- | CR 207.2c's ability words, each its constructor.
abilityWords :: [Text.Text]
abilityWords = fmap (Text.pack . show) [minBound .. maxBound :: AbilityWord.AbilityWord]

-- | The keywords written as a heading (CR 702), and legacy, a keyword ability by
-- Inspirational Antelope's ruling of 2019-11-12.
headingKeywords :: [Text.Text]
headingKeywords = fmap Text.pack ["Boast", "Exhaust", "Forecast", "Infinity", "Legacy", "MaxSpeed", "PowerUp", "Solved", "Visit"]

-- | CR 702.5: what Filter.HasNamedAbility calls an enchant ability.
enchant :: Text.Text
enchant = Text.pack "enchant"

-- | CR 207.2c / 702: each keyword ability and ability word once, as a word of a
-- deck list ("first-strike") beside what 'namesIn' writes for it. No keyword
-- action, as exert is, whatever Keyword.Type.Exert keeps (CR 701.43).
everyNamed :: [(Text.Text, Text.Text)]
everyNamed =
  let unnamed = [KeywordFamily.ClassLevel, KeywordFamily.Exert, KeywordFamily.PartnerText, KeywordFamily.PartnerWith]
      constructors = enchant : abilityWords <> headingKeywords <> fmap constructorOf Keyword.Type.nullary <> fmap (Text.pack . show) (filter (\family -> Foldable.notElem family unnamed) [minBound ..])
      hyphenated = Text.drop 1 . Text.concatMap (\c -> if Char.isLower c then Text.singleton c else Text.pack ['-', Char.toLower c])
      capitalised t = Text.toUpper (Text.take 1 t) <> Text.drop 1 t
   in fmap (\(key, word) -> (word, key)) (Map.toList (Map.fromList (fmap (\name -> (Text.Extra.headingKey name, hyphenated (capitalised name))) constructors)))

-- | The keyword actions a line names, by the longest of 'phrases' and 'others'
-- at each word.
actionsIn :: Text.Text -> Set.Set KeywordAction.KeywordAction
actionsIn =
  let wordy c = Char.isAlphaNum c || Foldable.elem c ("-'/+~" :: String)
      pause = Text.singleton '.'
      tokens = Text.words . Text.concatMap (\c -> if wordy c || c == ' ' then Text.singleton c else Text.pack " . ") . Text.toLower
      -- "Counter" the action opens a clause or follows one of these; anything
      -- else before it is the kind or number of a counter (CR 122.1).
      verbal previous = Foldable.elem previous (pause : fmap Text.pack ["may", "instead", "then", "and", "or", "to", "would", "you"])
      go previous line = case line of
        [] -> Set.empty
        word : rest ->
          let admitted = Maybe.isNothing previous || Foldable.any verbal previous || word /= Text.pack "counter"
              found = if admitted then Foldable.find (\(more, _) -> List.isPrefixOf more rest) (Map.findWithDefault [] word phrasebook) else Nothing
           in case found of
                Nothing -> go (Just word) rest
                Just (more, action) -> foldMap Set.singleton action <> go (Just (maybe word snd (List.unsnoc more))) (drop (Foldable.length more) rest)
   in go Nothing . tokens

-- | 'phrases' and 'others' by their first word, the longest first: what follows
-- it, and the action named.
phrasebook :: Map.Map Text.Text [([Text.Text], Maybe KeywordAction.KeywordAction)]
phrasebook =
  let entry action phrase = case Text.words (Text.pack phrase) of
        [] -> []
        first : rest -> [(first, [(rest, action)])]
      every = (others >>= entry Nothing) <> (do action <- [minBound ..]; phrase <- phrases action; entry (Just action) phrase)
   in fmap (List.sortOn (Ord.Down . Foldable.length . fst)) (Map.fromListWith (<>) every)

-- | What holds an action's word and names none: a zone (CR 406), and keywords.
others :: [String]
others = ["in exile", "from exile", "into exile", "double strike", "double agenda", "double team", "triple strike"]

-- | CR 701: how a text names each keyword action. "Tapped", "untapped",
-- "attached" and "activated" are left out, saying what something is (CR 110.5,
-- 113.3b, 701.3b).
phrases :: KeywordAction.KeywordAction -> [String]
phrases action = case action of
  KeywordAction.Activate -> ["activate", "activates", "activating"]
  KeywordAction.Attach -> ["attach", "attaches", "attaching"]
  KeywordAction.Behold -> ["behold", "beholds", "beheld"]
  KeywordAction.Cast -> ["cast", "casts", "casting"]
  KeywordAction.Counter -> ["counter target", "counter that", "counter it", "counter up", "counter all", "counter the", "counter each", "counter a", "counters target", "counters that", "counters a", "countered", "countering"]
  KeywordAction.Create -> ["create", "creates", "created", "creating"]
  KeywordAction.Destroy -> ["destroy", "destroys", "destroyed", "destroying"]
  KeywordAction.Discard -> ["discard", "discards", "discarded", "discarding"]
  KeywordAction.Double -> ["double", "doubles", "doubled", "doubling"]
  KeywordAction.Triple -> ["triple", "triples", "tripled", "tripling"]
  KeywordAction.Exchange -> ["exchange", "exchanges", "exchanged", "exchanging"]
  KeywordAction.Exile -> ["exile", "exiles", "exiled", "exiling"]
  KeywordAction.Fight -> ["fight", "fights", "fought", "fighting"]
  KeywordAction.Goad -> ["goad", "goads", "goaded", "goading"]
  KeywordAction.Investigate -> ["investigate", "investigates", "investigated", "investigating"]
  KeywordAction.Mill -> ["mill", "mills", "milled", "milling"]
  KeywordAction.Play -> ["play", "plays", "played", "playing"]
  KeywordAction.Regenerate -> ["regenerate", "regenerates", "regenerated", "regenerating"]
  KeywordAction.Reveal -> ["reveal", "reveals", "revealed", "revealing"]
  KeywordAction.Sacrifice -> ["sacrifice", "sacrifices", "sacrificed", "sacrificing"]
  KeywordAction.Scry -> ["scry", "scries", "scried", "scrying"]
  KeywordAction.Search -> ["search", "searches", "searched", "searching"]
  KeywordAction.Shuffle -> ["shuffle", "shuffles", "shuffled", "shuffling"]
  KeywordAction.Surveil -> ["surveil", "surveils", "surveiled", "surveilled", "surveiling", "surveilling"]
  KeywordAction.Tap -> ["tap", "taps", "tapping"]
  KeywordAction.Untap -> ["untap", "untaps", "untapping"]
  KeywordAction.Transform -> ["transform", "transforms", "transformed", "transforming"]
  KeywordAction.Convert -> ["convert", "converts", "converted", "converting"]
  KeywordAction.Fateseal -> ["fateseal", "fateseals", "fatesealed", "fatesealing"]
  KeywordAction.Clash -> ["clash", "clashes", "clashed", "clashing"]
  KeywordAction.Planeswalk -> ["planeswalk", "planeswalks", "planeswalked", "planeswalking"]
  KeywordAction.SetInMotion -> ["set in motion", "scheme in motion", "schemes in motion"]
  KeywordAction.Abandon -> ["abandon", "abandons", "abandoned", "abandoning"]
  KeywordAction.Proliferate -> ["proliferate", "proliferates", "proliferated", "proliferating"]
  KeywordAction.Detain -> ["detain", "detains", "detained", "detaining"]
  KeywordAction.Populate -> ["populate", "populates", "populated", "populating"]
  KeywordAction.Monstrosity -> ["monstrosity"]
  KeywordAction.Vote -> ["vote", "votes", "voted", "voting"]
  KeywordAction.Bolster -> ["bolster", "bolsters", "bolstered", "bolstering"]
  KeywordAction.Manifest -> ["manifest", "manifests", "manifested", "manifesting"]
  KeywordAction.Support -> ["support", "supports", "supported", "supporting"]
  KeywordAction.Meld -> ["meld", "melds", "melded", "melding"]
  KeywordAction.Exert -> ["exert", "exerts", "exerted", "exerting"]
  KeywordAction.Explore -> ["explore", "explores", "explored", "exploring"]
  KeywordAction.Assemble -> ["assemble", "assembles", "assembled", "assembling"]
  KeywordAction.Adapt -> ["adapt", "adapts", "adapted", "adapting"]
  KeywordAction.Amass -> ["amass", "amasses", "amassed", "amassing"]
  KeywordAction.Learn -> ["learn", "learns", "learned", "learning"]
  KeywordAction.VentureIntoTheDungeon -> ["venture into the dungeon", "ventures into the dungeon", "ventured into the dungeon", "venture into"]
  KeywordAction.Connive -> ["connive", "connives", "connived", "conniving"]
  KeywordAction.OpenAnAttraction -> ["open an attraction", "opens an attraction", "open two attractions"]
  KeywordAction.RollToVisitYourAttractions -> ["roll to visit", "rolls to visit", "rolled to visit"]
  KeywordAction.Incubate -> ["incubate", "incubates", "incubated", "incubating"]
  KeywordAction.TheRingTemptsYou -> ["ring tempts you", "ring tempted you", "ring tempts"]
  KeywordAction.FaceAVillainousChoice -> ["villainous choice", "villainous choices"]
  KeywordAction.TimeTravel -> ["time travel", "time travels", "time traveled"]
  KeywordAction.Discover -> ["discover", "discovers", "discovered", "discovering"]
  KeywordAction.Cloak -> ["cloak", "cloaks", "cloaked", "cloaking"]
  KeywordAction.CollectEvidence -> ["collect evidence", "collects evidence", "collected evidence"]
  KeywordAction.Suspect -> ["suspect", "suspects", "suspected", "suspecting"]
  KeywordAction.Forage -> ["forage", "forages", "foraged", "foraging"]
  KeywordAction.ManifestDread -> ["manifest dread", "manifests dread", "manifested dread"]
  KeywordAction.Endure -> ["endure", "endures", "endured", "enduring"]
  KeywordAction.Harness -> ["harness", "harnesses", "harnessed", "harnessing"]
  KeywordAction.Airbend -> ["airbend", "airbends", "airbending", "airbent"]
  KeywordAction.Earthbend -> ["earthbend", "earthbends", "earthbending", "earthbent"]
  KeywordAction.Waterbend -> ["waterbend", "waterbends", "waterbending", "waterbent"]
  KeywordAction.Blight -> ["blight", "blights", "blighted", "blighting"]
  KeywordAction.Heal -> ["heal", "heals", "healed", "healing"]
  KeywordAction.Recruit -> ["recruit", "recruits", "recruited", "recruiting"]
  KeywordAction.EmpowerJace -> ["empower jace", "empowers jace"]
  KeywordAction.Assimilate -> ["assimilate", "assimilates", "assimilated", "assimilating"]
