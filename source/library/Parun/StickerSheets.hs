{-# LANGUAGE Safe #-}

-- | CR 123.2: the sticker sheets parun ships, one per file under
-- data/sticker-sheets, read the way Parun.Registry reads cards. Sheets are not
-- cards, so they are not in the card registry.
module Parun.StickerSheets where

import qualified Data.ByteString as ByteString
import qualified Data.List as List
import qualified Data.Text as Text
import qualified Data.Text.Encoding as Encoding
import qualified Parun.Codec.StickerSheet as StickerSheet
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.StickerSheet as StickerSheet.Type

-- | The sheet corpus's root beneath a data directory, Parun.Registry.rootIn's
-- posture.
rootIn :: DataRoot.DataRoot -> FilePath
rootIn dataRoot = DataRoot.unwrap dataRoot <> "/sticker-sheets"

-- | What a sheet file's bytes mean, Parun.Registry.parseCard's posture.
parse :: ByteString.ByteString -> Either Text.Text StickerSheet.Type.StickerSheet
parse bytes = do
  contents <- either (\err -> Left (Text.pack ("not valid UTF-8: " <> show err))) Right (Encoding.decodeUtf8' bytes)
  Common.parse contents >>= Codec.decode StickerSheet.codec

-- | Every sheet file in a root, ascending by path, Parun.Registry.loadRoot's
-- posture.
loadRoot :: FilePath -> IO [(FilePath, Either Text.Text StickerSheet.Type.StickerSheet)]
loadRoot root = do
  entries <- fmap List.sort (Directory.listDirectory root)
  let paths = fmap (\entry -> root <> "/" <> entry) (filter (List.isSuffixOf ".json") entries)
  traverse (\path -> fmap (\bytes -> (path, parse bytes)) (ByteString.readFile path)) paths
