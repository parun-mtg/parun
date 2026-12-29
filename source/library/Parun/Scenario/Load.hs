{-# LANGUAGE Safe #-}

-- Reads scenarios from disk: data/scenarios, and any file a caller names; and
-- the puzzles of data/puzzles.
module Parun.Scenario.Load where

import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified Data.Traversable as Traversable
import qualified Parun.Codec.Puzzle as Puzzle
import qualified Parun.Codec.Scenario as Scenario
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Puzzle as Puzzle.Type
import qualified Parun.Types.Scenario as Scenario.Type

-- | The scenarios beneath a data directory, as Parun.Registry.rootIn finds
-- its cards.
rootIn :: DataRoot.DataRoot -> FilePath
rootIn dataRoot = DataRoot.unwrap dataRoot <> "/scenarios"

-- | The puzzles beneath a data directory, a listing 'listRoot' gives.
puzzlesIn :: DataRoot.DataRoot -> FilePath
puzzlesIn dataRoot = DataRoot.unwrap dataRoot <> "/puzzles"

-- | A data directory's scenario-manifest.json, the scenarios worth looking
-- at in the web client's replay (Parun.Browser.Replay), by theme.
manifestPath :: DataRoot.DataRoot -> FilePath
manifestPath dataRoot = DataRoot.unwrap dataRoot <> "/scenario-manifest.json"

-- | Each theme's scenarios, a name beneath the root less its extension.
parseManifest :: ByteString.ByteString -> Either Text.Text (Map.Map Text.Text [Text.Text])
parseManifest = decodeWith (Common.textMap id Right (Common.list Common.text))

-- | scenario-titles.json, each scenario's description by its name, which
-- script/build-web.sh writes beside the manifest so the replay lists every
-- scenario by its title without decoding each.
titlesPath :: DataRoot.DataRoot -> FilePath
titlesPath dataRoot = DataRoot.unwrap dataRoot <> "/scenario-titles.json"

-- | Each scenario's description, by a name beneath the root less its
-- extension.
parseTitles :: ByteString.ByteString -> Either Text.Text (Map.Map Text.Text Text.Text)
parseTitles = decodeWith (Common.textMap id Right Common.text)

-- | Decoded as UTF-8 explicitly, for Parun.Registry.parseCard's reason.
parse :: ByteString.ByteString -> Either Text.Text Scenario.Type.Scenario
parse = decodeWith Scenario.codec

-- | A puzzle's file, as 'parse' reads a scenario's.
parsePuzzle :: ByteString.ByteString -> Either Text.Text Puzzle.Type.Puzzle
parsePuzzle = decodeWith Puzzle.codec

-- | A file's bytes as UTF-8 JSON, decoded by the codec.
decodeWith :: Codec.Codec a -> ByteString.ByteString -> Either Text.Text a
decodeWith codec bytes = do
  contents <- Encoding.Extra.decodeUtf8 bytes
  Common.parse contents >>= Codec.decode codec

-- | Every .json file beneath a root, ascending by path, read no further: a
-- caller decodes each with 'loadFile'.
listRoot :: FilePath -> IO [FilePath]
listRoot dir = do
  entries <- fmap (fmap Text.pack) (Directory.listDirectory dir)
  found <- Traversable.for entries $ \entry -> do
    let path = dir <> "/" <> Text.unpack entry
    -- A name ending in .json is a file's, so only another is looked at.
    if Text.isSuffixOf (Text.pack ".json") entry
      then pure (entry, [path])
      else do
        nested <- Directory.doesDirectoryExist path
        if nested then fmap ((,) (Text.snoc entry '/')) (listRoot path) else pure (entry, [])
  -- Each directory sorted alone, one within it by its name and slash, which is
  -- the order of the paths without comparing the prefixes they share.
  pure (Foldable.concatMap snd (List.sortOn fst found))

loadFile :: FilePath -> IO (FilePath, Either Text.Text Scenario.Type.Scenario)
loadFile path = fmap (\bytes -> (path, parse bytes)) (ByteString.readFile path)
