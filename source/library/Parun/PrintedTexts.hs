{-# LANGUAGE Safe #-}

-- | The words printed on the pool's cards' printings, which no rule reads:
-- data/printed-texts.json, script/ingest/printed-texts.jq's output, kept out
-- of Parun.Registry since only a client showing a card's text needs it.
module Parun.PrintedTexts where

import qualified Data.ByteString as ByteString
import qualified Data.Map.Strict as Map
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Parun.Codec.PrintedTexts as Codec.PrintedTexts
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Natural as Natural
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.PrintedTexts as PrintedTexts
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | Where the shipped texts are beneath a data directory.
pathIn :: DataRoot.DataRoot -> FilePath
pathIn dataRoot = DataRoot.unwrap dataRoot <> "/printed-texts.json"

-- | The texts a file holds.
load :: FilePath -> IO (Either Text.Text PrintedTexts.PrintedTexts)
load path = do
  bytes <- ByteString.readFile path
  pure (Encoding.Extra.decodeUtf8 bytes >>= Common.parse >>= Codec.decode Codec.PrintedTexts.codec)

-- | What each face of the printing says, in the card's order, Nothing where
-- none is recorded; empty where none is for any face.
facesOf :: PrintingIdentity.PrintingIdentity -> PrintedTexts.PrintedTexts -> [Maybe Text.Text]
facesOf identity texts =
  let at n = Seq.lookup (Natural.toIntSaturating n) (PrintedTexts.texts texts)
   in foldMap (fmap (>>= at)) (Map.lookup (PrintingIdentity.set identity) (PrintedTexts.printings texts) >>= Map.lookup (PrintingIdentity.number identity))
