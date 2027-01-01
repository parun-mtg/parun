{-# LANGUAGE Safe #-}

-- | What a deck browser says of a deck from reading its cards: worked out for
-- the decks parun ships as the web client is built (script/deck-facts.js), and
-- in the browser for the rest.
module Parun.Web.DeckFacts where

import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Data.Map.Lazy as LazyMap
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Codec.Color as Color.Codec
import qualified Parun.DeckList as DeckList
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.Fields as Fields
import qualified Parun.Legality as Legality
import qualified Parun.Play.Command as Command
import qualified Parun.Registry as Registry
import qualified Parun.Registry.Bundle as Bundle
import qualified Parun.Types.Card as Card
import qualified Parun.Types.Color as Color
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.GameSettings as GameSettings
import qualified Parun.Web.DeckBrowser as DeckBrowser
import qualified Parun.Web.Lobby as Lobby

data DeckFacts = MkDeckFacts
  { -- | Its cards' colours (Lobby.deckColours).
    colours :: Set.Set Color.Color,
    -- | How many cards its main deck holds (Lobby.mainCount).
    size :: Natural.Natural,
    -- | Its spells by mana value ('curveOf').
    curve :: [Natural.Natural],
    -- | The built formats it is legal in ('legalFormats').
    legalIn :: Set.Set Text.Text
  }
  deriving (Eq, Show)

codec :: Codec.Codec DeckFacts
codec =
  Fields.object $
    MkDeckFacts
      <$> Fields.required "colours" (Common.set Color.Codec.codec) colours
      <*> Fields.required "size" Common.natural size
      <*> Fields.required "curve" (Common.list Common.natural) curve
      <*> Fields.required "legalIn" (Common.set Common.text) legalIn

-- | A deck list's facts, of the cards in the files given under this root.
factsOf :: FilePath -> LazyMap.Map FilePath (Either Text.Text Card.Card) -> Registry.Registry Identity.Identity -> [(Text.Text, Legality.Checker)] -> Text.Text -> DeckFacts
factsOf root byFile registry checks contents =
  MkDeckFacts
    { colours = Lobby.deckColours (Lobby.colourIn root byFile) contents,
      size = Lobby.mainCount contents,
      curve = curveOf root byFile contents,
      legalIn = legalFormats registry checks contents
    }

-- | A deck list's spells by mana value (DeckBrowser.curveOf).
curveOf :: FilePath -> LazyMap.Map FilePath (Either Text.Text Card.Card) -> Text.Text -> [Natural.Natural]
curveOf root byFile = DeckBrowser.curveOf . fmap (uncurry (Lobby.lineOf root byFile)) . Lobby.mainEntries

-- | The formats a deck list is legal in, of those whose checks are given:
-- those finding nothing wrong. A list with a bad line is legal in none.
legalFormats :: Registry.Registry Identity.Identity -> [(Text.Text, Legality.Checker)] -> Text.Text -> Set.Set Text.Text
legalFormats registry checks contents = case Command.loadText registry "deck" contents of
  Left _ -> Set.empty
  Right listed -> Set.fromList (fmap fst (filter (\(_, checker) -> Foldable.null (checker GameSettings.plain Nothing (DeckList.deck listed))) checks))

-- | Where the web client's data directory holds its decks' facts, if it does.
bundlePath :: DataRoot.DataRoot -> FilePath
bundlePath dataRoot = DataRoot.unwrap dataRoot <> "/deck-facts.bundle"

-- | Decks' facts by name, as that file holds them.
pack :: Map.Map Text.Text DeckFacts -> Text.Text
pack = Bundle.render codec

-- | 'pack''s inverse, without any deck whose facts do not decode.
unpack :: ByteString.ByteString -> Map.Map Text.Text DeckFacts
unpack = Map.mapMaybe (either (const Nothing) Just) . Bundle.table codec
