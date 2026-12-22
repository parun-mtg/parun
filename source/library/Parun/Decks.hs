{-# LANGUAGE Safe #-}

-- | The deck lists parun ships, each a deck list as Parun.DeckList reads it, in
-- data/decks/sets/CODE by set: preconstructed decks to play with `parun play`,
-- and all.txt for a finished set, naming each of its cards once: not a deck to
-- play, but the proof that every card of the set loads. CODE is the set's code
-- in lower case, plus an underscore where Windows reserves the code as a
-- device name (con_), as MTGJSON names its files; setCode reads it.
module Parun.Decks where

import qualified Control.Monad as Monad
import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Data.Traversable as Traversable
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.DataRoot as DataRoot

-- | The deck corpus's root beneath a data directory, Parun.Registry.rootIn's
-- posture.
rootIn :: DataRoot.DataRoot -> FilePath
rootIn dataRoot = DataRoot.unwrap dataRoot <> "/decks"

-- | Where the sets data/decks/sets holds are named and dated, which the web
-- client's deck browser reads (Parun.Web.DeckBrowser.releasesOf).
setsPath :: DataRoot.DataRoot -> FilePath
setsPath dataRoot = rootIn dataRoot <> "/sets.json"

-- | A set's code, as its directory beneath data/decks/sets names it, less the
-- underscore a code Windows reserves takes: "con_" is "con".
setCode :: Text.Text -> Text.Text
setCode dir = Maybe.fromMaybe dir (Text.stripSuffix (Text.pack "_") dir)

-- | Every deck file beneath a root, ascending by path.
listRoot :: FilePath -> IO [FilePath]
listRoot = fmap List.sort . deckFiles

deckFiles :: FilePath -> IO [FilePath]
deckFiles dir = do
  entries <- Directory.listDirectory dir
  fmap Foldable.concat . Traversable.for entries $ \entry -> do
    let path = dir <> "/" <> entry
    nested <- Directory.doesDirectoryExist path
    if nested
      then deckFiles path
      else
        pure
          (Monad.guard (List.isSuffixOf ".txt" entry) *> [path])

-- | One deck file's text, decoded as UTF-8 explicitly for
-- Parun.Registry.parseCard's reason.
loadFile :: FilePath -> IO (Either Text.Text Text.Text)
loadFile = fmap (either (\err -> Left (Text.pack ("not valid UTF-8: " <> show err))) Right . Encoding.decodeUtf8') . ByteString.readFile
