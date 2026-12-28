{-# LANGUAGE Safe #-}

-- | The sets whose boosters parun can open, one file each in data/boosters,
-- script/ingest/boosters.jq's output: every set with a play booster, or else a
-- draft booster, whose every card is in the pool. A file is named by its set's
-- code as a directory of data/decks/sets is (Parun.Decks.setCode).
module Parun.Boosters where

import qualified Data.ByteString as ByteString
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.Booster as Codec.Booster
import qualified Parun.Decks as Decks
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.Booster as Booster
import qualified Parun.Types.DataRoot as DataRoot

-- | Where the files are beneath a data directory.
rootIn :: DataRoot.DataRoot -> FilePath
rootIn dataRoot = DataRoot.unwrap dataRoot <> "/boosters"

-- | Every set with a file beneath a root, by its code as MTGJSON writes it.
listRoot :: FilePath -> IO (Map.Map Text.Text FilePath)
listRoot root = do
  entries <- Directory.listDirectory root
  let coded entry = (\stem -> (Text.toUpper (Decks.setCode stem), root <> "/" <> entry)) <$> Text.stripSuffix (Text.pack ".json") (Text.pack entry)
  pure (Map.fromList (Maybe.mapMaybe coded entries))

-- | What a file says a set's boosters hold.
load :: FilePath -> IO (Either Text.Text Booster.Booster)
load path = do
  bytes <- ByteString.readFile path
  pure (Encoding.Extra.decodeUtf8 bytes >>= Common.parse >>= Codec.decode Codec.Booster.codec)
