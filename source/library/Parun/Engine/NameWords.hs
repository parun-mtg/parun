{-# LANGUAGE Safe #-}

-- | CR 123.6a: the words of a name as name stickers count them, and CR
-- 123.6d-e's letter and vowel reads. Pure text, no game state.
module Parun.Engine.NameWords where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Types.CardName as CardName

-- | CR 123.6a: a blank line, a run of underscores, is not a word.
isBlank :: Text.Text -> Bool
isBlank token = not (Text.null token) && Text.all (== '_') token

-- | CR 123.6a: "_____-o-saurus" is one hyphenated word.
wordsOf :: CardName.CardName -> [Text.Text]
wordsOf = filter (not . isBlank) . Text.words . CardName.unwrap

-- | CR 123.6a.
wordCount :: CardName.CardName -> Natural.Type.Natural
wordCount = Natural.length . wordsOf

-- | CR 123.6b-c: @word@ after the first @k@ words, or at the end of a name
-- with fewer. A blank is no word and stays (CR 123.6a); which side of it the
-- word lands on changes no word's position and nothing reads it.
insertAfter :: Natural.Type.Natural -> Text.Text -> CardName.CardName -> CardName.CardName
insertAfter k word name =
  let go :: Natural.Type.Natural -> [Text.Text] -> [Text.Text]
      go n tokens = case (n, tokens) of
        (0, _) -> word : tokens
        (_, []) -> [word]
        (_, token : rest) -> token : go (if isBlank token then n else n - 1) rest
   in CardName.MkCardName (Text.unwords (go k (Text.words (CardName.unwrap name))))

-- | A printed name, or none for a name that is only a blank
-- (docs/decisions/what-stet-deletes-from-a-name.md).
printed :: CardName.CardName -> Set.Set CardName.CardName
printed name = if Foldable.null (wordsOf name) then Set.empty else Set.singleton name

-- | The name without the character `initial` reads, or Nothing where no letter
-- or digit is left (docs/decisions/what-stet-deletes-from-a-name.md).
deleteInitial :: CardName.CardName -> Maybe CardName.CardName
deleteInitial name =
  let (before, rest) = Text.break (not . passedOver) (CardName.unwrap name)
      left = Text.unwords (Text.words (before <> Text.drop 1 rest))
   in if Text.all passedOver left then Nothing else Just (CardName.MkCardName left)

-- | CR 123.6d: what a name's first letter is read past.
passedOver :: Char -> Bool
passedOver c = Char.isSpace c || Char.isPunctuation c

-- | CR 123.6d, either case.
letterCount :: Text.Text -> Text.Text -> Natural.Type.Natural
letterCount letters text =
  let wanted = Set.fromList (Text.unpack (Text.toLower letters))
   in Natural.length (filter (\c -> Set.member c wanted) (Text.unpack (Text.toLower text)))

-- | CR 123.6d.
alphabet :: [Char]
alphabet = ['A' .. 'Z']

-- | CR 123.6d: a letter's 1-based position in the alphabet, either case.
letterPosition :: Char -> Maybe Natural.Type.Natural
letterPosition c = fmap fst (Foldable.find ((== Char.toUpper c) . snd) (zip [1 ..] alphabet))

-- | letterPosition's inverse.
letterAt :: Natural.Type.Natural -> Maybe Char
letterAt n = lookup n (zip [1 ..] alphabet)

-- | CR 123.6d: whether the text's first letter, spaces and punctuation
-- ignored (_____ _____ Rocketship's ruling), is the one at this position.
beginsWithLetterAt :: Natural.Type.Natural -> Text.Text -> Bool
beginsWithLetterAt n text = initialLetter text == Just n

-- | CR 123.6a / 123.6d: whether the name's first word holds the letter at this
-- position, either case.
firstWordHasLetterAt :: Natural.Type.Natural -> CardName.CardName -> Bool
firstWordHasLetterAt n name = Foldable.any (Foldable.any ((== Just n) . letterPosition) . Text.unpack) (take 1 (wordsOf name))

-- | CR 123.6d: the position of the letter the text starts with, spaces and
-- punctuation, a blank's underscores among them, ignored (Knight in _____
-- Armor's ruling); Nothing where it starts with no letter, a digit or a
-- symbol, or holds nothing else.
initialLetter :: Text.Text -> Maybe Natural.Type.Natural
initialLetter text = initial text >>= letterPosition

-- | CR 123.6d: the letter the text starts with, upper case, whatever its
-- alphabet; as initialLetter otherwise.
initial :: Text.Text -> Maybe Char
initial text = fmap Char.toUpper (Text.find (not . passedOver) text >>= \c -> if Char.isLetter c then Just c else Nothing)

-- | The first letter the text holds, upper case, whatever its alphabet and with
-- any accent: docs/decisions/which-letter-is-an-artists-first.md.
firstLetter :: Text.Text -> Maybe Char
firstLetter = fmap Char.toUpper . Text.find Char.isLetter

-- | Treacherous Trapezist's "alliterative": two or more capitalized words, by CR
-- 123.6a's count of words, begin with the same letter, adjacent or not (its
-- rulings).
alliterative :: CardName.CardName -> Bool
alliterative name =
  let capital word = do
        c <- Text.find (not . Char.isPunctuation) word
        Monad.guard (Char.isUpper c)
        Just (unaccented c)
      capitals = Maybe.mapMaybe capital (wordsOf name)
   in Foldable.length capitals > Set.size (Set.fromList capitals)

-- | Whether the name's first word is this one, either case, the punctuation
-- around it aside.
firstWordIs :: Text.Text -> CardName.CardName -> Bool
firstWordIs word name = fmap bareWord (Maybe.listToMaybe (wordsOf name)) == Just (bareWord word)

-- | The complete words of a name, upper case, without the punctuation around
-- them: docs/decisions/when-two-names-share-a-complete-word.md.
completeWords :: CardName.CardName -> Set.Set Text.Text
completeWords = Set.fromList . filter (not . Text.null) . fmap bareWord . wordsOf

-- | A word, upper case, without the punctuation around it.
bareWord :: Text.Text -> Text.Text
bareWord = Text.toUpper . Text.dropAround (not . Char.isAlphaNum)

-- | The different letters of the English alphabet a name holds, upper case:
-- docs/decisions/which-letters-now-i-know-my-abcs-finds.md.
englishLetters :: CardName.CardName -> Set.Set Char
englishLetters = Set.intersection (Set.fromList alphabet) . Set.fromList . Text.unpack . Text.toUpper . CardName.unwrap

-- | A name's place in alphabetical order, as a number that keeps the order:
-- docs/decisions/how-names-are-put-in-alphabetical-order.md.
alphabeticalPlace :: CardName.CardName -> Integer
alphabeticalPlace name =
  let ranked = " 0123456789" <> alphabet
      base = toInteger (Foldable.length ranked) + 1
      rank :: Char -> Integer
      rank c = maybe 0 fst (Foldable.find ((== c) . snd) (zip [1 ..] ranked))
      plain = Text.filter ((> 0) . rank) (Text.map (unaccented . Char.toUpper) (CardName.unwrap name))
      spelled :: [Integer]
      spelled = fmap rank (Text.unpack (Text.unwords (Text.words plain)))
   in Foldable.foldl' (\acc digit -> acc * base + digit) 0 (take longestName (spelled <> repeat 0))

-- | How many characters of a name alphabeticalPlace reads; the longest name
-- printed has 141.
longestName :: Int
longestName = 160

-- | An upper-case letter without its accent, for the letters printed names use.
unaccented :: Char -> Char
unaccented c = maybe c snd (Foldable.find (Foldable.elem c . fst) [("ÀÁÂÃÄ" :: String, 'A'), ("ÈÉÊË", 'E'), ("ÌÍÎÏ", 'I'), ("Ñ", 'N'), ("ÒÓÔÕÖŌ", 'O'), ("ÙÚÛÜ", 'U')])

-- | CR 123.6d: how many letters the text holds, either case; a space,
-- hyphen or apostrophe is none.
letterTotal :: Text.Text -> Natural.Type.Natural
letterTotal = Natural.length . filter Char.isLetter . Text.unpack

-- | CR 123.6e: how many different vowels, A, E, I, O, U and Y, either case.
uniqueVowels :: Text.Text -> Natural.Type.Natural
uniqueVowels text = Natural.length (Set.filter (\c -> Foldable.elem c ("aeiouy" :: String)) (Set.fromList (Text.unpack (Text.toLower text))))
