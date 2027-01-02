{-# LANGUAGE Safe #-}

-- The one comparison both sides of the Oracle check go through: a card's
-- stamped text and what Parun.Oracle renders for it. Everything this absorbs
-- goes unchecked, so it absorbs only what the DSL does not record: reminder
-- text, the order of lines and of a line's comma-separated pieces, letter
-- case, and how the card names itself. 'withoutFlavorWords' absorbs, on the
-- stamped side alone, one more thing the DSL does not record.
module Parun.Oracle.Normalise where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Types.AbilityWord as AbilityWord
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TypeLine as TypeLine

-- | Oracle text as a multiset of lowercase pieces: reminder text dropped (CR
-- 207.2a), self-reference unified ('selfReferences'), and each line split at
-- commas and semicolons, so "Flying, vigilance" and "Flying\nVigilance" agree.
-- A semicolon separates keywords too, as older Oracle text writes a keyword
-- line ("Haste; horsemanship", Lu Bu, Master-at-Arms).
normalise :: TypeLine.TypeLine -> CardName.CardName -> Text.Text -> [Text.Text]
normalise line name =
  List.sort
    . filter (not . Text.null)
    . fmap Text.strip
    . Foldable.concatMap (Text.Extra.splitOn (',' :| " "))
    . Foldable.concatMap (Text.Extra.splitOn (';' :| " "))
    . Text.lines
    . selfReferences line name
    . Text.toLower
    . withoutReminders

-- | Lowercase text with every way a card names itself written "~": its name; a
-- legendary name's part before the comma, or a one-word one before " the " or "
-- of " (CR 201.5c: "Arcanis", "Kiora"); its first and last words, for a name of
-- three or more ("Captain Kirk"); such a name less a closing regnal numeral
-- ("King Darien"); the words before " of " when two or more ("Jedit Ojanen");
-- and "this creature" and its siblings (CR 700.7).
--
-- A named character's "he", "she" or "him" is written "it", as the renderer
-- writes the source, and "his owner" and "her owner" "its owner", as with its
-- sneak or additional cost or its combat damage. "Her" is also a possessive, so
-- it is written "it" only after "counter on" or "counters on" (Mockingbird, Bobbi
-- Morse) and in "put her into" (God-Eternal Bontu).
--
-- A legendary card or a planeswalker goes by its 'givenNames' too.
selfReferences :: TypeLine.TypeLine -> CardName.CardName -> Text.Text -> Text.Text
selfReferences line name =
  let full = Text.toLower (CardName.unwrap name)
      short = Text.takeWhile (/= ',') full
      epithet separator =
        let (before, after) = Text.Extra.breakOn (Text.pack separator) full
         in if Text.null after || Text.any (== ' ') before then Text.empty else before
      -- A name of two or more words before " of ": "Jedit Ojanen" for Jedit Ojanen of Efrava.
      beforeOf =
        let (before, after) = Text.Extra.breakOn (Text.pack " of ") full
         in if Text.null after || Foldable.length (Text.words before) < 2 then Text.empty else before
      titled = case Text.words short of
        title : _ : rest | Just (_, final) <- List.unsnoc rest -> Text.unwords [title, final]
        _ -> Text.empty
      regnal = case List.unsnoc (Text.words short) of
        Just (rest@(_ : _ : _), numeral) | Text.all (\x -> Foldable.elem x ("ivxlc" :: String)) numeral -> Text.unwords rest
        _ -> Text.empty
      -- What it is, but for a planeswalker, is no name for it: "a Curse", Curse of
      -- Misfortunes.
      called t = if Set.notMember CardType.Planeswalker (TypeLine.types line) && Foldable.elem t (fmap subtypeName (TypeLine.subtypes line)) then Text.empty else t
   in referring ([full, short, titled, regnal, beforeOf] <> fmap (called . epithet) [" the ", " of "]) (givenNames line full)

-- | What a legendary card or a planeswalker with no comma in its lowercase name
-- is called for short (CR 201.5c): the words before " the ", " and " or " da "
-- ("Tor Wauki", "Shang-Chi"), and the first of two words, or of two before
-- those ("Zurgo", "Ezio").
--
-- Not a word the text may use for something else: a subtype (Dragon Cultist),
-- but for a planeswalker's own (Garruk Relentless), an article, or "space",
-- which opens a keyword (CR 702.158, Space Beleren).
givenNames :: TypeLine.TypeLine -> Text.Text -> [Text.Text]
givenNames line full =
  let planeswalker = Set.member CardType.Planeswalker (TypeLine.types line)
      stem = Foldable.foldl' (\t separator -> fst (Text.Extra.breakOn (Text.pack separator) t)) full [" the ", " and ", " da "]
      first = case Text.words stem of
        [word, _] -> [word]
        _ -> []
      own = if planeswalker then fmap subtypeName (TypeLine.subtypes line) else []
   in if (planeswalker || Set.member (Supertype.Listed ListedSupertype.Legendary) (TypeLine.supertypes line)) && not (Text.any (== ',') full)
        then filter (\word -> Set.notMember word ordinaryWords || Foldable.elem word own) (stem : first)
        else []

-- | The lowercase words 'givenNames' leaves alone.
ordinaryWords :: Set.Set Text.Text
ordinaryWords = Set.fromList (fmap Text.pack ["a", "an", "the", "space"] <> fmap subtypeName Subtype.everyWorded)

-- | A subtype's word in lowercase.
subtypeName :: Subtype.Subtype -> Text.Text
subtypeName = Text.toLower . Subtype.subtypeWord

-- | 'selfReferences' by the whole name alone.
fullReferences :: CardName.CardName -> Text.Text -> Text.Text
fullReferences name = referring [Text.toLower (CardName.unwrap name)] []

-- | 'selfReferences' by no name, only "this creature" and the like.
nounReferences :: Text.Text -> Text.Text
nounReferences = referring [] []

-- | Lowercase text with the names given and "this creature" written "~". One of
-- the second names after "named" opens another card's, and stays ("a card named
-- Nissa's Chosen", Nissa Revane). In a quoted ability "this creature", "this
-- token" and "this emblem" are the object holding it, and the name is the object
-- granting it (CR 201.5a), which is written "^".
referring :: [Text.Text] -> [Text.Text] -> Text.Text -> Text.Text
referring names given text =
  let nouns = fmap (\noun -> Text.pack ("this " <> noun)) ["creature", "spell", "artifact", "enchantment", "land", "permanent", "card", "planeswalker", "aura", "equipment", "vehicle", "scheme", "class", "case", "saga", "siege", "battle", "spacecraft", "room", "contraption"]
      written symbol needles t = Foldable.foldl' (\u needle -> replaceWord needle (Text.pack symbol) u) t needles
      -- Each of the nouns looked for only where any of them may be.
      calling needles t = if Text.isInfixOf (Text.pack "this ") t then written "~" needles t else t
      called symbol t = Foldable.foldl' (\u name -> replaceWordUnless (Text.isSuffixOf (Text.pack "named ")) name (Text.pack symbol) u) (named_ symbol t) given
      -- "Roll a six-sided die" is no roll of Six-Sided Die.
      named_ symbol t = Foldable.foldl' (\u name -> replaceWordUnless (Text.isSuffixOf (Text.pack "roll a ")) name (Text.pack symbol) u) t names
      unquoted = called "~" . calling nouns
      quoted = called "^" . calling (Text.pack "this token" : Text.pack "this emblem" : nouns)
      -- A quotation never runs over a line break.
      marked = Text.intercalate (Text.pack "\"") . List.zipWith id (cycle [unquoted, quoted]) . Text.Extra.splitOn (pure '"')
      named = Text.intercalate (Text.pack "\n") (fmap marked (Text.Extra.splitOn (pure '\n') text))
      pronouns = fmap (\pronoun -> (pronoun, "it")) ["he", "she", "him"] <> [("counter on her", "counter on it"), ("counters on her", "counters on it"), ("put her into", "put it into")] <> (do whose <- ["his", "her"]; what <- [" owner", " sneak cost", " additional cost", " other types", " combat damage"]; pure (whose <> what, "its" <> what))
   in Foldable.foldl' (\t (pronoun, replacement) -> replaceWord (Text.pack pronoun) (Text.pack replacement) t) named pronouns

-- | Every occurrence of the needle standing as whole words replaced, so a card
-- named Shock leaves "shockwave" alone.
replaceWord :: Text.Text -> Text.Text -> Text.Text -> Text.Text
replaceWord = replaceWordUnless (const False)

-- | 'replaceWord', but where what stands before the needle, back to the one
-- before it, passes the test.
replaceWordUnless :: (Text.Text -> Bool) -> Text.Text -> Text.Text -> Text.Text -> Text.Text
replaceWordUnless spared needle replacement haystack =
  let wordy = maybe False Char.isAlphaNum
      final = fmap snd . Text.unsnoc
      go previous rest = case Text.Extra.breakOn needle rest of
        (prefix, match)
          | Text.null match -> prefix
          | otherwise ->
              let after = Text.drop (Text.length needle) match
                  before = Monad.mplus (final prefix) previous
                  bounded = not (wordy before) && not (wordy (fmap fst (Text.uncons after))) && not (spared prefix)
                  kept = if bounded then replacement else needle
               in prefix <> kept <> go (final needle) after
   in if Text.null needle then haystack else go Nothing haystack

-- | The text with every parenthesised span removed, nested ones included, and
-- the spaces before each: "you get {E} (an energy counter)." is "you get {E}.".
withoutReminders :: Text.Text -> Text.Text
withoutReminders t = if Text.isInfixOf (Text.pack "(") t then foldMap snd (filter (not . fst) (reminders t)) else t

-- | The text cut where reminder text (CR 207.2a) starts and stops, each piece
-- with whether it is reminder text: a parenthesised span, nested ones
-- included, and the spaces before it. A line break is never part of one, so a
-- span running over it is a piece on each line (Those Old Scientists), and a
-- run of breaks is a piece of its own.
reminders :: Text.Text -> [(Bool, Text.Text)]
reminders =
  let go depth string = case string of
        [] -> []
        '(' : rest -> (True, '(') : go (depth + 1) rest
        ')' : rest | depth > 0 -> (True, ')') : go (depth - 1) rest
        ' ' : rest | '(' : _ <- dropWhile (== ' ') rest -> (True, ' ') : go depth rest
        c : rest -> (depth > 0 && c /= '\n', c) : go depth rest
      piece xs = (fst (NonEmpty.head xs), Text.pack (Foldable.toList (fmap snd xs)))
   in fmap piece . NonEmpty.groupBy (\(r, c) (q, d) -> r == q && (c == '\n') == (d == '\n')) . go (0 :: Int) . Text.unpack

-- | Oracle text with the flavor word heading each line or mode dropped (CR
-- 207.2d): what precedes a line's first " \8212 ", past a mode's bullet, when
-- that is a phrase (it opens with a letter or digit and holds no sentence or
-- reminder punctuation; "10,000 Needles" and, in a mode, "Plain, Simple Garak"
-- pass) that is neither an ability word (CR 207.2c) nor a keyword the renderer
-- prints (CR 720.3, 702.159a, 702.178a).
--
-- A chapter or station symbol (CR 715.2, 722.2) stays and what heads the text
-- after it goes, for a chapter only a heading in capitalised words. Only the
-- stamped side goes through this, so a heading the renderer prints that is not
-- an ability word fails the check until it is exempted here.
withoutFlavorWords :: Text.Text -> Text.Text
withoutFlavorWords = withoutHeadingsBut (abilityWordKeys <> Set.fromList (fmap headingKey anchors <> fmap Text.pack ["boast", "exhaust", "forecast", "maxspeed", "powerup", "solved", "tosolve", "visit", "maxspeed"]))

-- | The words a permanent chooses between as it enters, each naming abilities it
-- then has (CR 614.12c), as they are printed.
anchors :: [Text.Text]
anchors = fmap Text.pack ["Abzan", "Believe", "Brotherhood", "Doubt", "Dragons", "Enclave", "Jeskai", "Khans", "Legion", "Mardu", "Mirran", "NCR", "Phyrexian", "Sultai", "Temur"]

abilityWordKeys :: Set.Set Text.Text
abilityWordKeys = Set.fromList (fmap (headingKey . Text.pack . show) [minBound .. maxBound :: AbilityWord.AbilityWord])

-- | The ability words heading a text's lines (CR 207.2c), each with its dash.
abilityWords :: Text.Text -> [Text.Text]
abilityWords text = do
  line <- Text.lines text
  let dash = Text.pack " \8212 "
      (heading, rest) = Text.Extra.breakOn dash line
  Monad.guard (not (Text.null rest) && Set.member (headingKey heading) abilityWordKeys)
  pure (heading <> dash)

-- | A heading's letters and digits, as 'withoutHeadingsBut' looks it up.
headingKey :: Text.Text -> Text.Text
headingKey = Text.toLower . Text.filter Char.isAlphaNum

-- | Oracle text with each heading dropped but those whose 'headingKey' is given.
-- "Suspend 17 \8212 {0}" has no heading, and is respelled as suspend is written,
-- as The Multifaceted Phyrexian's ninjutsu is, which lacks its period too.
withoutHeadingsBut :: Set.Set Text.Text -> Text.Text -> Text.Text
withoutHeadingsBut kept =
  let unheaded line = case Text.stripPrefix bullet line of
        Just mode -> bullet <> unbulleted ".:;(\"{" mode
        Nothing
          | (n, rest) <- Text.span Char.isDigit line, not (Text.null n), Just said <- Text.stripPrefix station rest -> n <> station <> unbulleted ".,:;(\"{" said
          -- A line of a results table (CR 706.3a) printed with a dash
          -- (Six-Sided Die), as the renderer writes one.
          | (n, rest) <- Text.span Char.isDigit line, not (Text.null n), Just said <- Text.stripPrefix dash rest -> n <> Text.pack " | " <> said
          | Just (n, rest) <- Text.span Char.isDigit <$> Text.stripPrefix suspend line, not (Text.null n), Just cost <- Text.stripPrefix dash rest -> suspend <> n <> Text.strip dash <> cost
          | Just cost <- Text.stripPrefix (ninjutsu <> dash) line, (said, reminder) <- Text.Extra.breakOn (Text.pack " (") cost -> ninjutsu <> Text.strip dash <> said <> Text.pack "." <> reminder
          | otherwise -> unbulleted ".,:;(\"{" line
      unbulleted punctuation line = case Text.Extra.breakOn dash line of
        (heading, rest)
          | not (Text.null rest), flavorWord punctuation heading -> Text.drop (Text.length dash) rest
          | not (Text.null rest), chapters heading, let said = Text.drop (Text.length dash) rest, titled (fst (Text.Extra.breakOn dash said)) -> heading <> dash <> unbulleted punctuation said
        _ -> line
      bullet = Text.pack "\8226 "
      dash = Text.pack " \8212 "
      station = Text.pack "+ | "
      suspend = Text.pack "Suspend "
      ninjutsu = Text.pack "Fixed commander ninjutsu"
      chapters = Foldable.all (\n -> not (Text.null n) && Text.all (\x -> Foldable.elem x ("IVX" :: String)) n) . Text.Extra.splitOn (',' :| " ")
      titled = Foldable.all (maybe False (not . Char.isLower . fst) . Text.uncons) . Text.words
      -- Three periods end no sentence: "Would You Like A...?".
      flavorWord punctuation heading =
        maybe False (Char.isAlphaNum . fst) (Text.uncons heading)
          && not (Text.any (\x -> Foldable.elem x punctuation) (Text.replace (Text.pack "...") Text.empty (withoutThousandsSeparators heading)))
          && not (Text.all (\x -> Foldable.elem x ("IVX" :: String)) heading)
          && Set.notMember (headingKey heading) kept
      withoutThousandsSeparators heading =
        let cs = Text.unpack heading
         in Text.pack
              (fmap (\(_, c, _) -> c) (filter (\(before, c, after) -> not (c == ',' && Char.isDigit before && Char.isDigit after)) (List.zip3 (' ' : cs) cs (drop 1 cs <> " "))))
      -- A list of modes opened with no space before its dash (Tragda, the Burner).
      spaced line = case Text.stripSuffix (Text.singleton '\8212') line of
        Just opening | not (Text.null opening), not (Text.isSuffixOf (Text.singleton ' ') opening) -> opening <> Text.stripEnd dash
        _ -> line
   in Text.intercalate (Text.pack "\n") . fmap (spaced . unheaded) . Text.Extra.splitOn (pure '\n')
