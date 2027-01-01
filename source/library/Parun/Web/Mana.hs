{-# LANGUAGE Safe #-}

-- | Text with its symbols drawn: the brace-delimited ones ({G}, {2}, {T},
-- {W/U}, CR 107) and loyalty costs ([+1], CR 107.7), each in Parun's own
-- drawings, its own text kept as its tooltip and read aloud as words.
module Parun.Web.Mana where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Text as Text
import qualified Numeric
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Normalise as Normalise
import qualified Parun.Play.Wording as Wording
import qualified Parun.Types.Mana as Mana
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html

-- | The text, each symbol in it drawn; text outside them as it is.
rich :: Text.Text -> [Html.Html msg]
rich t =
  let braced inside = if Text.null inside || Text.any (\c -> Char.isSpace c || c == '{') inside then Nothing else Just (symbol inside)
   in let (before, rest) = Text.break (\c -> c == '{' || c == '[') t
          plain = Monad.guard (not (Text.null before)) *> [Element.text before]
       in case Text.uncons rest of
            Nothing -> plain
            Just (opening, afterOpening) ->
              let (inside, closing) = Text.Extra.breakOn (Text.singleton (if opening == '{' then '}' else ']')) afterOpening
                  drawn = if opening == '{' then braced inside else loyalty inside
               in case drawn of
                    Just html | not (Text.null closing) -> plain <> [html] <> rich (Text.drop 1 closing)
                    _ -> plain <> [Element.text (Text.singleton opening)] <> rich afterOpening

-- | How a text's reminders are revealed (page.js, style.css).
data Reveal
  = -- | By the words each explains, which take a tap and the keyboard's focus.
    MkEach
  | -- | By what holds the text: a preview, which shows none, or a button,
    -- which can hold no other.
    MkHeld
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | A face's Oracle text, given a line each: a paragraph with these classes for
-- each line that says anything, its symbols drawn and its reminder text (CR
-- 207.2a) hidden behind the words it explains, or a marker where it stands
-- alone. A land's own mana ability (ownMana) is drawn as any other text.
oracle :: Reveal -> [String] -> [Text.Text] -> [Html.Html msg]
oracle reveal classes texts =
  let breaks = Text.isPrefixOf (Text.singleton '\n') . snd
      draw pieces = case pieces of
        [] -> []
        (False, t) : (True, reminder) : rest
          | (before, words') <- explained t,
            not (Text.null words') ->
              rich before <> [reminded reveal (Element.el "span" ["term"] [] (rich words')) reminder] <> draw rest
        (True, reminder) : rest ->
          reminded reveal marker reminder : draw rest
        (False, t) : rest -> rich t <> draw rest
      marker = Element.el "span" ["term", "marker"] [] [Element.el "span" [] [Element.attr "aria-hidden" (Text.pack "true")] [Element.string "(\x2026)"], Element.el "span" ["sr-only"] [] [Element.string "Reminder text"]]
      paragraph line
        | ownMana line = foldMap (rich . snd) line
        | otherwise = draw line
   in fmap (Element.el "p" classes [] . paragraph . NonEmpty.toList)
        . filter (Foldable.any (not . Text.null . Text.strip . snd))
        . NonEmpty.groupBy (\x y -> breaks x == breaks y)
        . Normalise.reminders
        $ Text.intercalate (Text.singleton '\n') texts

-- | What a reminder explains, and the reminder, hidden until it is revealed.
reminded :: Reveal -> Html.Html msg -> Text.Text -> Html.Html msg
reminded reveal term reminder =
  let stop = case reveal of
        MkEach -> [Element.attr "role" (Text.pack "button"), Element.attr "tabindex" (Text.pack "0")]
        MkHeld -> []
   in Element.el "span" ["reminded"] stop [term, Element.el "span" ["reminder"] [] (rich reminder)]

-- | The text before a reminder cut where what it explains starts: the last
-- sentence, past a mode's bullet.
explained :: Text.Text -> (Text.Text, Text.Text)
explained t =
  let ends = fmap Text.pack [". ", ".\" ", ".) "]
      shorter x y = if Text.length (snd y) < Text.length (snd x) then y else x
      (before, sentence) = Foldable.foldl' shorter (Text.empty, t) . filter (not . Text.null . fst) $ fmap (\end -> Text.Extra.breakOnEnd end t) ends
      (lead, words') = Text.span (\c -> Char.isSpace c || c == '\x2022') sentence
   in (before <> lead, words')

-- | Whether a line, cut by 'Normalise.reminders', is a land's own mana ability
-- in parentheses (CR 305.6): "({T}: Add {G}.)", or Dryad Arbor's "(This land
-- ... has "{T}: Add {G}.")".
ownMana :: (Foldable f) => f (Bool, Text.Text) -> Bool
ownMana line =
  Foldable.all (\(reminding, t) -> reminding || Text.null (Text.strip t)) line
    && Foldable.any (Text.isInfixOf (Text.pack "{T}: Add ") . snd) line

-- | A cost's symbols, drawn.
cost :: ManaCost.ManaCost -> Html.Html msg
cost c = Element.el "span" ["cost"] [] . rich $ Wording.manaCost c

-- | A pool, each type's symbol once with its count past one: {U}×3 {G}.
-- Read aloud as "3 blue, 1 green".
pool :: Mana.Mana -> Html.Html msg
pool mana =
  let totals = Wording.manaTotals mana
      -- One element to a type, so no line breaks between symbol and count.
      group (t, n) = Element.el "span" ["mana-group"] [] . rich $ Text.pack "{" <> Wording.manaType t <> Text.pack "}" <> (if n > 1 then Text.pack ("\x00d7" <> show n) else Text.empty)
      said (t, n) = Text.pack (show n <> " ") <> spoken (Wording.manaType t)
   in Element.el "span" ["mana-pool"] [Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (Text.intercalate (Text.pack ", ") (fmap said totals))] (List.intersperse (Element.string " ") (fmap group totals))

-- | A motif the page's sprite draws (index.html), as the @<symbol>@ whose
-- id is 'motifId'; Parun.Web.ManaSpec proves the two lists equal.
data Motif
  = MkWhite
  | MkBlue
  | MkBlack
  | MkRed
  | MkGreen
  | MkColorless
  | MkSnow
  | MkTap
  | MkUntap
  | MkEnergy
  | MkPhyrexian
  | MkTicket
  | MkPawprint
  | MkAcorn
  | MkLandDrop
  | MkLegendary
  | MkChaos
  | MkPlaneswalker
  deriving (Bounded, Enum, Eq, Ord, Show)

-- | The id of a motif's @<symbol>@ in the sprite.
motifId :: Motif -> Text.Text
motifId motif = Text.pack . ("ms-" <>) $ case motif of
  MkWhite -> "w"
  MkBlue -> "u"
  MkBlack -> "b"
  MkRed -> "r"
  MkGreen -> "g"
  MkColorless -> "c"
  MkSnow -> "snow"
  MkTap -> "tap"
  MkUntap -> "untap"
  MkEnergy -> "energy"
  MkPhyrexian -> "phyrexian"
  MkTicket -> "ticket"
  MkPawprint -> "paw"
  MkAcorn -> "acorn"
  MkLandDrop -> "land-drop"
  MkLegendary -> "legendary"
  MkChaos -> "chaos"
  MkPlaneswalker -> "planeswalker"

-- | What a circle, or one half of it, shows.
data Mark
  = -- | A motif from the sprite.
    MkMotif Motif
  | -- | Text: {2/W}'s 2.
    MkLetters Text.Text
  deriving (Eq, Show)

-- | A tint, the style sheet's @bg-@ and @fg-@ classes, and a mark on it.
data Part = MkPart Text.Text Mark
  deriving (Eq, Show)

-- | A symbol's shape.
data Drawing
  = -- | Text in a pill: a number, a variable, or a symbol with no motif.
    MkPill Text.Text
  | -- | One circle.
    MkWhole Part
  | -- | A circle split corner to corner, the first part above (CR 107.4e).
    MkSplit Part Part
  | -- | The left half of a circle ({HW}).
    MkHalf Part
  deriving (Eq, Show)

-- | A colour letter's part.
coloured :: Text.Text -> Maybe Part
coloured letter =
  let tinted tint = MkPart (Text.pack tint) . MkMotif
   in case Text.unpack letter of
        "W" -> Just $ tinted "w" MkWhite
        "U" -> Just $ tinted "u" MkBlue
        "B" -> Just $ tinted "b" MkBlack
        "R" -> Just $ tinted "r" MkRed
        "G" -> Just $ tinted "g" MkGreen
        "C" -> Just $ tinted "c" MkColorless
        _ -> Nothing

-- | The motif of a symbol drawn alone on a plain circle.
standalone :: Text.Text -> Maybe Motif
standalone letters = case Text.unpack letters of
  "S" -> Just MkSnow
  "T" -> Just MkTap
  "Q" -> Just MkUntap
  "E" -> Just MkEnergy
  -- CR 107.4g
  "H" -> Just MkPhyrexian
  -- CR 107.17
  "TK" -> Just MkTicket
  -- CR 107.18: alone, P is the pawprint; after a slash, Phyrexian (CR 107.4f).
  "P" -> Just MkPawprint
  "A" -> Just MkAcorn
  "D" -> Just MkLandDrop
  "L" -> Just MkLegendary
  -- CR 107.12
  "CHAOS" -> Just MkChaos
  -- CR 107.11
  "PW" -> Just MkPlaneswalker
  _ -> Nothing

-- | How the symbol inside these braces is drawn.
drawing :: Text.Text -> Drawing
drawing inside =
  let upper = Text.toUpper inside
      p = Text.pack "P"
      plain = MkPart (Text.pack "generic")
      -- CR 107.4: a hybrid's half is a colour or, in a monocolored hybrid, a number.
      half letters = case coloured letters of
        Nothing | not (Text.null letters), Text.all Char.isDigit letters -> Just (plain (MkLetters letters))
        part -> part
      phyrexian letters = fmap (\(MkPart tint _) -> MkPart tint (MkMotif MkPhyrexian)) (coloured letters)
   in case Text.Extra.splitOn (pure '/') upper of
        [one]
          | Just part <- coloured one -> MkWhole part
          | Just motif <- standalone one -> MkWhole (plain (MkMotif motif))
          | Just ('H', colour) <- Text.uncons one, Just part <- coloured colour -> MkHalf part
        [one, two]
          | two == p, Just part <- phyrexian one -> MkWhole part
          | Just first <- half one, Just second <- half two -> MkSplit first second
        [one, two, three]
          | three == p, Just first <- phyrexian one, Just second <- phyrexian two -> MkSplit first second
        _ -> MkPill (Text.filter (/= '/') upper)

-- | One symbol, by what is inside its braces.
symbol :: Text.Text -> Html.Html msg
symbol inside =
  let svg = Element.el "svg" [] [Element.attr "viewBox" (Text.pack "0 0 32 32"), Element.attr "aria-hidden" (Text.pack "true")]
      whole part@(MkPart tint _) = [circle [classOf "bg-" tint] 16, shown part 0 32, rim]
      circle classes r = Element.el "circle" classes [number "cx" 16, number "cy" 16, number "r" r] []
      -- An edge, so a pale circle keeps its shape on a pale page.
      rim = circle ["rim"] 15.5
      backing (MkPart tint _) d = Element.el "path" [classOf "bg-" tint] [Element.attr "d" (Text.pack d)] []
      upperLeft = "M27.31 4.69A16 16 0 0 0 4.69 27.31Z"
      lowerRight = "M27.31 4.69A16 16 0 0 1 4.69 27.31Z"
      -- A mark in the square from (at, at), size across.
      shown (MkPart tint mark) at size = case mark of
        MkMotif motif -> Element.el "use" [classOf "fg-" tint] [Element.attr "href" (Text.pack "#" <> motifId motif), number "x" at, number "y" at, number "width" size, number "height" size] []
        MkLetters letters -> Element.el "text" [classOf "fg-" tint] [number "x" (at + size / 2), number "y" (at + size / 2), number "font-size" (size * 0.6)] [Element.text letters]
      classOf prefix tint = prefix <> Text.unpack tint
   in let labelled classes = Element.el "span" ("ms" : classes) [Element.attr "title" (Text.pack "{" <> inside <> Text.pack "}"), Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (spoken inside)]
       in case drawing inside of
            MkPill letters -> labelled ["ms-generic"] [Element.text letters]
            MkWhole part -> labelled [] [svg (whole part)]
            MkSplit first second -> labelled ["hybrid"] [svg [backing first upperLeft, backing second lowerRight, shown first 1.5 18, shown second 12.5 18, rim]]
            MkHalf part -> labelled ["half"] [svg [Element.el "g" [] [Element.attr "clip-path" (Text.pack "url(#ms-left)")] (whole part)]]

-- | A coordinate attribute, to two decimal places at most.
number :: String -> Double -> Attribute.Attribute msg
number name = Element.attr name . decimal

-- | A coordinate, to two decimal places at most.
decimal :: Double -> Text.Text
decimal n =
  let shown = Numeric.showFFloat (Just 2) n ""
      trimmed = reverse . dropWhile (== '.') . dropWhile (== '0') $ reverse shown
   in Text.pack trimmed

-- | A loyalty cost's symbol, by what is inside its brackets: up for a gain,
-- down for a loss, level for zero (CR 107.7); Nothing for anything else
-- in brackets.
loyalty :: Text.Text -> Maybe (Html.Html msg)
loyalty inside = do
  (direction, sign, said, amount) <- case Text.uncons inside of
    Just ('+', rest) -> Just ("up", "+", "plus ", rest)
    Just (c, rest) | c == '-' || c == '\x2212' -> Just ("down", "\x2212", "minus ", rest)
    _ -> Just ("level", "", "", inside)
  let number' = not (Text.null amount) && (Text.all Char.isDigit amount || amount == Text.pack "X")
  if number' && (direction /= "level" || amount == Text.pack "0")
    then Just $ Element.el "span" ["loyalty-cost", direction] [Element.attr "title" (Text.pack "[" <> inside <> Text.pack "]"), Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (Text.pack ("loyalty " <> said) <> amount)] [Element.text (Text.pack sign <> amount)]
    else Nothing

-- | A symbol read aloud: "green", "2 generic", "white or blue",
-- "Phyrexian green", "tap".
spoken :: Text.Text -> Text.Text
spoken inside =
  let word part = case Text.unpack part of
        "W" -> Text.pack "white"
        "U" -> Text.pack "blue"
        "B" -> Text.pack "black"
        "R" -> Text.pack "red"
        "G" -> Text.pack "green"
        "C" -> Text.pack "colorless"
        "S" -> Text.pack "snow"
        "T" -> Text.pack "tap"
        "Q" -> Text.pack "untap"
        "E" -> Text.pack "energy"
        "H" -> Text.pack "Phyrexian"
        "TK" -> Text.pack "ticket"
        "P" -> Text.pack "pawprint"
        "A" -> Text.pack "acorn"
        "D" -> Text.pack "land drop"
        "L" -> Text.pack "legendary"
        "CHAOS" -> Text.pack "chaos"
        "PW" -> Text.pack "planeswalker"
        "X" -> Text.pack "X"
        "Y" -> Text.pack "Y"
        "Z" -> Text.pack "Z"
        'H' : colour | Just _ <- coloured (Text.pack colour) -> Text.pack "half " <> word (Text.pack colour)
        _ -> part <> Text.pack " generic"
      choice = Text.intercalate (Text.pack " or ") . fmap word
   in case reverse (Text.Extra.splitOn (pure '/') (Text.toUpper inside)) of
        p : colours@(_ : _) | p == Text.pack "P" -> Text.pack "Phyrexian " <> choice (reverse colours)
        parts -> choice (reverse parts)
