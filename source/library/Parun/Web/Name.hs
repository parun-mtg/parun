{-# LANGUAGE Safe #-}

-- | Seats' names (#10659): the list a seat picks from, which alone crosses
-- the wire between browsers, and a name typed on this device, which never
-- leaves it.
module Parun.Web.Name where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Naming as Naming
import qualified Parun.Types.PlayerId as PlayerId

-- | A seat's name.
data Name
  = -- | One on the list ('roster'), which another browser may be told.
    MkListed Text.Text
  | -- | One typed on this device, shown only here.
    MkTyped Text.Text
  deriving (Eq, Ord, Show)

-- | Every name a seat may pick, one per initial: the only names that cross
-- the wire.
roster :: [Text.Text]
roster =
  fmap
    Text.pack
    ["Aaron", "Ben", "Chloe", "Daniel", "Emma", "Fiona", "Gabriel", "Hiro", "Isaac", "Julia", "Kenji", "Lucas", "Maya", "Noah", "Oscar", "Pedro", "Quinn", "Rafael", "Sam", "Theo", "Uma", "Vera", "Wes", "Ximena", "Yuki", "Zoe"]

-- | This text, if it is exactly a name on the list: what a browser accepts
-- from the wire, and all it sends.
onList :: Text.Text -> Maybe Text.Text
onList t = Foldable.find (== t) roster

-- | The listed name this text is exactly.
listed :: Text.Text -> Maybe Name
listed = fmap MkListed . onList

-- | The name this text, picked or typed, gives a seat: a name on the list
-- as it is, else the text cleaned ('cleaned'); none where that leaves
-- nothing or a name the game reserves ('reserved').
chosen :: Text.Text -> Maybe Name
chosen t = case listed t of
  Just name -> Just name
  Nothing ->
    let typed = cleaned t
     in if Text.null typed || reserved typed then Nothing else Just (MkTyped typed)

-- | The most characters a typed name keeps.
longest :: Int
longest = 20

-- | Typed text without control, format (zero-width and bidi among them) or
-- line-breaking characters, its runs of white space made single spaces, and
-- cut to 'longest' characters.
cleaned :: Text.Text -> Text.Text
cleaned =
  let kept c = case Char.generalCategory c of
        Char.Control -> False
        Char.Format -> False
        Char.LineSeparator -> False
        Char.ParagraphSeparator -> False
        Char.Surrogate -> False
        Char.PrivateUse -> False
        Char.NotAssigned -> False
        _ -> True
   in Text.strip . Text.take longest . Text.unwords . Text.words . Text.filter kept

-- | Whether a name is one the game gives a seat itself, in any case: "You",
-- or "Player" and a number.
reserved :: Text.Text -> Bool
reserved t =
  let folded = Text.toCaseFold t
      number = Text.strip <$> Text.stripPrefix (Text.pack "player") folded
   in folded == Text.pack "you" || maybe False (\n -> not (Text.null n) && Text.all Char.isDigit n) number

-- | A name's text.
text :: Name -> Text.Text
text name = case name of
  MkListed t -> t
  MkTyped t -> t

-- | A name as another browser may be told it: a listed one only.
onWire :: Name -> Maybe Text.Text
onWire name = case name of
  MkListed t -> onList t
  MkTyped _ -> Nothing

-- | A name's initial, a named seat's avatar.
initial :: Name -> Text.Text
initial = Text.toUpper . Text.take 1 . text

-- | Each seat's label, in seat order, of its fallback and its name: the
-- name, followed by its seat number where another seat has the same one,
-- else the fallback.
labels :: [(Text.Text, Maybe Name)] -> [Text.Text]
labels seats =
  let key = Text.toCaseFold . text
      counts :: Map.Map Text.Text Int
      counts = Map.fromListWith (+) (fmap (\name -> (key name, 1)) (Maybe.mapMaybe snd seats))
   in do
        (n, (fallback, named)) <- zip [1 :: Int ..] seats
        pure (maybe fallback (\name -> if Map.findWithDefault 0 (key name) counts > 1 then text name <> Text.pack (" (seat " <> show n <> ")") else text name) named)

-- | What a game calls each of these seats, in seat order: each named one
-- by its label ('labels'), the rest left to their numbers.
naming :: [Maybe Name] -> Naming.Naming
naming seats =
  Naming.MkNaming
    ( Map.fromList
        ( do
            (n, Just _, label) <- zip3 [0 :: Natural.Natural ..] seats (labels (fmap ((,) Text.empty) seats))
            pure (PlayerId.MkPlayerId n, label)
        )
    )

-- | A name as another browser may be told it ('onWire'), as a name.
wired :: Name -> Maybe Name
wired = listed Monad.<=< onWire

-- | What another browser may be told a game calls each of these seats
-- ('wired'): no name typed here crosses the wire.
wiredNaming :: [Maybe Name] -> Naming.Naming
wiredNaming = naming . fmap (>>= wired)

-- | The listed names no seat of these holds.
free :: [Maybe Name] -> [Text.Text]
free held =
  let taken = fmap (Text.toCaseFold . text) (Maybe.catMaybes held)
   in filter (\t -> Foldable.notElem (Text.toCaseFold t) taken) roster

-- | The listed name a draw of `r` (any number) picks of those no seat of
-- these holds ('free'); none once every one is held.
drawn :: Int -> [Maybe Name] -> Maybe Name
drawn r held = case free held of
  [] -> Nothing
  names -> MkListed <$> Maybe.listToMaybe (drop (mod r (Foldable.length names)) names)
