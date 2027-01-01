{-# LANGUAGE Safe #-}

-- Grammars that run both ways: one definition parses a value out of text and
-- renders it back, so the two cannot drift apart. The idea is Rendel and
-- Ostermann's invertible syntax descriptions. The rest of Parun.Oracle.Syntax is
-- written in these.
module Parun.Oracle.Syntax.Grammar where

import qualified Control.Monad as Monad
import qualified Data.Bifunctor as Bifunctor
import qualified Data.Char as Char
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Ord as Ord
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Syntax.Attempt as Attempt

-- | Text that says an @a@, given and changing an @s@: what the words so far
-- have named. Both directions answer every reading, the preferred first, and
-- none for what the grammar does not cover.
data Grammar s a = MkGrammar
  { -- | What the text may open with. Leaving out a letter loses the readings that
    -- open with it, so a grammar wrapping another gives that one's.
    opens :: Opening,
    -- | The readings of a prefix of the text, which is in lower case, each with
    -- the rest of it.
    parse :: s -> Text.Text -> Attempt.Attempt (a, s, Text.Text),
    -- | The wordings of a value, cased as they read in the middle of a sentence.
    render :: s -> a -> [(Text.Text, s)]
  }

-- | What a grammar may open with, or nothing, where any text might do. 'choice'
-- tries only the grammars the text allows.
type Opening = Maybe Opened

data Opened = MkOpened
  { -- | Whether it may read no words at all.
    empties :: Bool,
    -- | The letters it may open with otherwise.
    letters :: Set.Set Char,
    -- | The words it opens with otherwise, one of these, in lower case: the empty
    -- one where they are not known.
    phrases :: [Text.Text]
  }

-- | Whether text may be opened so.
opened :: Opening -> Text.Text -> Bool
opened opening = case opening of
  Just o | not (empties o || Foldable.any Text.null (phrases o)) -> \t -> Foldable.any (\p -> Text.isPrefixOf p t) (phrases o)
  _ -> const True

-- | Any text might do.
anything :: Opening
anything = Nothing

-- | The first letter of one of these words or another, in lower case.
starting :: [String] -> Opening
starting literals = Just MkOpened {empties = Foldable.any Foldable.null literals, letters = Set.fromList (foldMap (fmap Char.toLower . take 1) literals), phrases = [Text.empty]}

-- | Exactly these words.
verbatim :: String -> Opening
verbatim literal = fmap (\o -> o {phrases = [Text.toLower (Text.pack literal)]}) (starting [literal])

-- | What any of these allow.
anyOf :: [Opening] -> Opening
anyOf openings = do
  each <- sequenceA openings
  pure MkOpened {empties = Foldable.any empties each, letters = foldMap letters each, phrases = shortest (Foldable.concatMap phrases each)}

-- | Words one of which opens any text one of those given does: those opening with
-- no other of them, or where they are many what they have in common.
shortest :: [Text.Text] -> [Text.Text]
shortest ps =
  let alone = Foldable.foldr (\p kept -> if Foldable.any (\q -> Text.isPrefixOf q p) kept then kept else p : filter (not . Text.isPrefixOf p) kept) [] ps
      common p q = maybe Text.empty (\(shared, _, _) -> shared) (Text.commonPrefixes p q)
   in if Foldable.null (drop 8 alone) then alone else [Foldable.foldr1 common alone]

-- | What the first allows, and the second where the first may read nothing.
followed :: Opening -> Opening -> Opening
followed first second = case first of
  Just o | empties o -> anyOf [Just o {empties = False}, second]
  _ -> first

-- | Whether text lacks the words that what is yet to be read opens with, so that
-- what comes before them need not be: a check that costs less. A period or comma
-- opening them may have been moved there out of a quotation, and a word or two
-- letters would tell little.
lacking :: Opening -> Text.Text -> Bool
lacking opening = case opening of
  Just o
    | needed <- fmap (\p -> if Foldable.any (\c -> Text.isPrefixOf (Text.singleton c) p) ".," then Text.drop 1 p else p) (phrases o),
      not (empties o),
      Foldable.all (\p -> Text.compareLength p 2 == GT) needed ->
        \t -> not (Foldable.any (\p -> Text.isInfixOf p t) needed)
  _ -> const False

-- | A grammar whose every reading holds words that open so.
expecting :: Opening -> Grammar s a -> Grammar s a
expecting opening g =
  let lacks = lacking opening
   in g {parse = \s t -> Attempt.unless (lacks t) (parse g s t)}

-- | The readings of the whole text.
readings :: Grammar s a -> s -> Text.Text -> [(a, s)]
readings g s = fst . stopping g s

-- | 'readings', and what is left of the text at the furthest place words, or the
-- end of the text, were looked for: where text with no reading stops.
stopping :: Grammar s a -> s -> Text.Text -> ([(a, s)], Text.Text)
stopping g s t =
  let tried = do
        (a, s1, rest) <- parse g s t
        Attempt.at rest (Monad.guard (Text.null rest) *> [(a, s1)])
   in (Attempt.readings tried, Text.takeEnd (Attempt.left tried) t)

-- | Exactly these words.
word :: String -> Grammar s ()
word literal =
  let text = Text.pack literal
      lower = Text.toLower text
   in MkGrammar
        { opens = verbatim literal,
          parse = \s t -> fmap (\rest -> ((), s, rest)) (Attempt.strip lower t),
          render = \s () -> [(text, s)]
        }

-- | One, then the other.
both :: Grammar s a -> Grammar s b -> Grammar s (a, b)
both first second = expecting (opens second) (joined first second)

-- | 'both', where the first is no more to read than what the other opens with is to
-- look for.
joined :: Grammar s a -> Grammar s b -> Grammar s (a, b)
joined first second =
  MkGrammar
    { opens = followed (opens first) (opens second),
      parse = \s t -> do
        (a, s1, t1) <- parse first s t
        (b, s2, t2) <- parse second s1 t1
        pure ((a, b), s2, t2),
      render = \s (a, b) -> do
        (t1, s1) <- render first s a
        (t2, s2) <- render second s1 b
        pure (t1 <> t2, s2)
    }

-- | 'both', what comes second worded once for all wordings of the first that leave
-- the same state: worded for each apart, those of a long text are too many to
-- look through.
sharing :: (Ord s) => Grammar s a -> Grammar s b -> Grammar s (a, b)
sharing first second = (both first second) {render = \s (a, b) -> continuing (\s1 -> render second s1 b) (render first s a)}

-- | Wordings, each followed by every one of what comes after it, which is worked
-- out once for each state.
continuing :: (Ord s) => (s -> [(Text.Text, s)]) -> [(Text.Text, s)] -> [(Text.Text, s)]
continuing next =
  let go seen ways = case ways of
        [] -> []
        (t, s) : rest ->
          let ends = Map.findWithDefault (next s) s seen
           in fmap (Bifunctor.first (t <>)) ends <> go (Map.insert s ends seen) rest
   in go Map.empty

-- | One, then what depends on it, whose values tell which one it was.
depending :: Grammar s a -> (b -> [a]) -> (a -> Grammar s b) -> Grammar s b
depending first told second =
  MkGrammar
    { opens = followed (opens first) anything,
      parse = \s t -> do
        (a, s1, t1) <- parse first s t
        parse (second a) s1 t1,
      render = \s b -> do
        a <- told b
        (t1, s1) <- render first s a
        (t2, s2) <- render (second a) s1 b
        pure (t1 <> t2, s2)
    }

-- | The words, then the grammar.
before :: String -> Grammar s a -> Grammar s a
before literal = partial (Just . snd) (\a -> Just ((), a)) . joined (word literal)

-- | The grammar, then the words.
after :: Grammar s a -> String -> Grammar s a
after g literal = partial (Just . fst) (\a -> Just (a, ())) (both g (word literal))

-- | Any of the grammars, the preferred first.
choice :: [Grammar s a] -> Grammar s a
choice gs =
  let -- The grammars to try by the next letter, and at any other or the end.
      allowing letter = trying (maybe True (\o -> empties o || Set.member letter (letters o)) . opens)
      byLetter = Map.fromSet allowing (foldMap (foldMap letters . opens) gs)
      rest = trying (maybe True empties . opens)
      trying allows = Foldable.foldr (tried . (\g -> (opened (opens g), parse g))) (\_ _ -> mempty) (filter allows gs)
      tried (allows, reads_) others s t = if allows t then reads_ s t <> others s t else others s t
   in MkGrammar
        { opens = anyOf (fmap opens gs),
          parse = \s t -> Attempt.at t [] <> maybe rest (\(letter, _) -> Map.findWithDefault rest letter byLetter) (Text.uncons t) s t,
          render = \s a -> Foldable.concatMap (\g -> render g s a) gs
        }

-- | The first grammar, and the second for text the first does not read just as far.
rather :: Grammar s a -> Grammar s a -> Grammar s a
rather first second =
  MkGrammar
    { opens = anyOf [opens first, opens second],
      parse = \s t ->
        let lengths = fmap (\(_, _, rest) -> Text.length rest) (Attempt.readings (parse first s t))
         in parse first s t <> Monad.mfilter (\(_, _, rest) -> Foldable.notElem (Text.length rest) lengths) (parse second s t),
      render = \s a -> render first s a <> render second s a
    }

-- | A grammar giving each reading once, however many ways the words come to it,
-- and each wording once, which would otherwise multiply with those of what
-- comes after.
distinct :: (Ord a, Ord s) => Grammar s a -> Grammar s a
distinct g = MkGrammar {opens = opens g, parse = \s t -> Attempt.among ListUtils.nubOrd (parse g s t), render = \s a -> ListUtils.nubOrd (render g s a)}

-- | A grammar for text opening with the words given, which it reads itself.
ahead :: String -> Grammar s a -> Grammar s a
ahead literal g = g {opens = verbatim literal, parse = \s t -> do _ <- Attempt.strip (Text.pack literal) t; parse g s t}

-- | The first grammar where the text goes on to say any of the words given, the
-- second where it does not, for what only later words need.
foreseeing :: [String] -> Grammar s a -> Grammar s a -> Grammar s a
foreseeing literals with without =
  MkGrammar
    { opens = anyOf [opens with, opens without],
      parse = \s t -> if Foldable.any (\literal -> Text.isInfixOf (Text.pack literal) t) literals then parse with s t else parse without s t,
      render = \s a -> render with s a <> render without s a
    }

-- | A grammar tried only where one of these, in lower case, is somewhere ahead.
whereSaid :: [String] -> Grammar s a -> Grammar s a
whereSaid needles g =
  let packed = fmap Text.pack needles
   in g {parse = \s t -> Attempt.at t [] <> (Monad.guard (Foldable.any (\w -> Text.isInfixOf w t) packed) *> parse g s t)}

-- | A grammar over another type. The functions must undo one another where both
-- answer, which nothing checks: prefer 'embed'.
partial :: (a -> Maybe b) -> (b -> Maybe a) -> Grammar s a -> Grammar s b
partial make match g =
  MkGrammar
    { opens = opens g,
      parse = \s t -> do
        (a, s1, rest) <- parse g s t
        b <- foldMap pure (make a)
        pure (b, s1, rest),
      render = \s b -> foldMap (render g s) (match b)
    }

-- | 'partial' in each of several ways, over words read once.
partials :: [(a -> Maybe b, b -> Maybe a)] -> Grammar s a -> Grammar s b
partials ways g =
  MkGrammar
    { opens = opens g,
      parse = \s t -> do
        (a, s1, rest) <- parse g s t
        b <- foldMap (\(make, _) -> foldMap pure (make a)) ways
        pure (b, s1, rest),
      render = \s b -> Foldable.concatMap (\(_, match) -> foldMap (render g s) (match b)) ways
    }

-- | A grammar whose every reading holds these words, tried only where the text
-- does: a check that costs less than reading what comes before them.
mentioning :: String -> Grammar s a -> Grammar s a
mentioning literal g =
  let words_ = Text.toLower (Text.pack literal)
   in g {parse = \s t -> if Text.isInfixOf words_ t then parse g s t else Attempt.at t []}

-- | 'after', tried only where the words come at all.
closed :: Grammar s a -> String -> Grammar s a
closed g literal = mentioning literal (after g literal)

-- | A grammar for what one sentence says.
unbroken :: Grammar s a -> Grammar s a
unbroken g =
  let whole = not . Text.isInfixOf (Text.pack ". ")
   in g
        { parse = \s t -> Monad.mfilter (\(_, _, rest) -> whole (Text.dropEnd (Text.length rest) t)) (parse g s t),
          render = \s a -> filter (whole . fst) (render g s a)
        }

-- | A grammar for the values the state admits.
admitting :: (s -> a -> Bool) -> Grammar s a -> Grammar s a
admitting admits g =
  MkGrammar
    { opens = opens g,
      parse = \s t -> Monad.mfilter (\(a, _, _) -> admits s a) (parse g s t),
      render = \s a -> Monad.guard (admits s a) *> render g s a
    }

-- | A grammar for the values @make@ builds. @match@ need only find the parts: a
-- value holding anything more than @make@ gives back has no wording, so a field
-- the words leave out is never silently dropped.
embed :: (Eq b) => (a -> b) -> (b -> Maybe a) -> Grammar s a -> Grammar s b
embed make match = partial (Just . make) (\b -> Monad.mfilter ((== b) . make) (match b))

-- | A list of one.
only :: (Eq a) => Grammar s a -> Grammar s [a]
only = embed pure (\as -> case as of [a] -> Just a; _ -> Nothing)

-- | The words for one value.
exactly :: (Eq a) => String -> a -> Grammar s a
exactly literal a = embed (const a) (const (Just ())) (word literal)

-- | A value out of a finite list, each spelled as given. The longest spelling the
-- text opens with wins, and it ends where a word does.
spelled :: (Ord a) => [(Text.Text, a)] -> Grammar s a
spelled entries =
  let spellings = Map.fromListWith (flip (<>)) (fmap (\(t, a) -> (Text.toLower t, [a])) entries)
      wordings = Map.fromListWith (flip (<>)) (fmap (\(t, a) -> (a, [t])) entries)
      -- The spellings each first word starts, the longest first: a spelling ends
      -- where a word does, so text opening with one opens with its first word.
      tables = fmap (List.sortOn (Ord.Down . Text.length . fst)) (Map.fromListWith (<>) (fmap (\(t, as) -> (Text.takeWhile Char.isAlphaNum t, [(t, as)])) (Map.toList spellings)))
      ends t = maybe True (not . Char.isAlphaNum . fst) (Text.uncons t)
      found t = do
        (prefix, values) <- Map.findWithDefault [] (Text.takeWhile Char.isAlphaNum t) tables
        rest <- foldMap pure (Text.stripPrefix prefix t)
        Monad.guard (ends rest || maybe False (not . Char.isAlphaNum . snd) (Text.unsnoc prefix))
        pure (values, rest)
   in MkGrammar
        { opens = if Foldable.null (drop 8 entries) then anyOf (fmap (verbatim . Text.unpack . fst) entries) else starting (fmap (Text.unpack . fst) entries),
          parse = \s t -> do
            (values, rest) <- Attempt.at t (take 1 (found t))
            a <- Attempt.each values
            pure (a, s, rest),
          render = \s a -> fmap (\t -> (t, s)) (Map.findWithDefault [] a wordings)
        }

-- | One or more, with a separator between.
separated :: Grammar s () -> Grammar s a -> Grammar s [a]
separated separator g =
  let more =
        MkGrammar
          { opens = anyOf [starting [""], followed (opens separator) (opens g)],
            parse = \s t ->
              ( do
                  ((), s1, t1) <- parse separator s t
                  parse (separated separator g) s1 t1
              )
                <> pure ([], s, t),
            render = \s as ->
              if Foldable.null as
                then [(Text.empty, s)]
                else do
                  (t1, s1) <- render separator s ()
                  (t2, s2) <- render (separated separator g) s1 as
                  pure (t1 <> t2, s2)
          }
   in partial (Just . uncurry (:)) List.uncons (both g more)

-- | One or more chunks run together, with a separator between. Every way of
-- cutting the list into chunks is a wording, longer chunks first.
chunked :: (Ord s) => Grammar s () -> Grammar s [a] -> Grammar s [a]
chunked = chunkedAt (\as -> reverse [1 .. Foldable.length as])

-- | The lengths after which a list ends or is cut between two neighbours that may
-- be apart.
between :: (a -> a -> Bool) -> [a] -> [Int]
between may as = fmap fst (filter snd (zip [1 ..] (zipWith may as (drop 1 as) <> fmap (const True) (take 1 as))))

-- | 'chunked', given how long the first chunk of a list may be, in order of
-- preference.
chunkedAt :: (Ord s) => ([a] -> [Int]) -> Grammar s () -> Grammar s [a] -> Grammar s [a]
chunkedAt = chunkedWhere (\_ _ -> True)

-- | 'chunkedAt', going on only from a chunk that is kept with the words after it:
-- what follows is worded for each.
chunkedWhere :: (Ord s) => (s -> Text.Text -> Bool) -> ([a] -> [Int]) -> Grammar s () -> Grammar s [a] -> Grammar s [a]
chunkedWhere keeps lengths separator g =
  let chunks = separated separator g
      rendering s as = do
        n <- lengths as
        let (chunk, rest) = splitAt n as
            ways = render g s chunk
        if Foldable.null rest
          then ways
          else continuing (\s2 -> rendering s2 rest) (filter (keeps s . fst) (continuing (\s1 -> render separator s1 ()) ways))
   in MkGrammar
        { opens = opens chunks,
          parse = \s t -> fmap (\(as, s1, t1) -> (Foldable.concat as, s1, t1)) (parse chunks s t),
          render = rendering
        }

-- | A list in prose: "a", "a or b", "a, b, or c". A conjunction with its own
-- comma keeps it in a list of two: "a, then b".
listed :: String -> Grammar s a -> Grammar s [a]
listed conjunction = listedBy [conjunction]

-- | 'listed' with any of several conjunctions, the first preferred. One taking an
-- article in ("or a") is read and not written, since which the next word takes is
-- not known here.
listedBy :: [String] -> Grammar s a -> Grammar s [a]
listedBy conjunctions g =
  let comma = List.isPrefixOf ","
      spaced c = if comma c then c <> " " else " " <> c <> " "
      closing c = if comma c then c <> " " else ", " <> c <> " "
      lowered = Text.toLower . Text.pack
      opening t = foldMap (\c -> Attempt.strip (lowered c) t)
      -- The items so far, last first, each prefix of the text read once.
      from s t as =
        let final literal = do
              rest <- opening t (fmap literal conjunctions)
              (a, s1, end) <- parse g s rest
              pure (reverse (a : as), s1, end)
            more = do
              rest <- Attempt.strip (Text.pack ", ") t
              (a, s1, end) <- parse g s rest
              from s1 end (a : as)
         in case as of
              [_] -> more <> final spaced <> pure (as, s, t)
              _ -> final closing <> more
   in MkGrammar
        { opens = opens g,
          parse = \s t -> do
            (a, s1, rest) <- parse g s t
            from s1 rest [a],
          render = \s as -> do
            c <- if Foldable.length as > 1 then filter (\c -> not (Foldable.any (\article -> List.isSuffixOf article c) [" a", " an"])) conjunctions else take 1 conjunctions
            let joints = case Foldable.length as of
                  2 -> [spaced c]
                  n -> replicate (n - 2) ", " <> [closing c]
                go state items = case items of
                  [] -> [(Text.empty, state)]
                  (joint, a) : rest -> do
                    (t1, s1) <- render g state a
                    (t2, s2) <- go s1 rest
                    pure (Text.pack joint <> t1 <> t2, s2)
            Monad.guard (not (Foldable.null as))
            go s (zip ("" : joints) as)
        }

-- | A whole number from zero in digits.
digits :: Grammar s Integer
digits =
  MkGrammar
    { opens = starting (fmap show [0 .. 9 :: Int]),
      parse = \s t ->
        let (number, rest) = Text.span Char.isDigit t
         in Attempt.at t $
              Monad.guard (not (Text.null number) && (number == Text.pack "0" || not (Text.isPrefixOf (Text.pack "0") number)))
                *> [(Text.foldl' (\n c -> n * 10 + toInteger (Char.digitToInt c)) 0 number, s, rest)],
      render = \s n -> Monad.guard (n >= 0) *> [(Text.pack (show n), s)]
    }
