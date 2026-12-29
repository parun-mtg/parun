{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers data/cards/*.json and the file-naming rule, Parun.Registry.filedAs and
-- Parun.Registry.cardPath -- through which it reaches Parun.Slug.fromText, whose
-- own spec is Parun.SlugSpec.
module Parun.CardsSpec where

import qualified Control.Monad as Monad
import qualified Control.Monad.IO.Class as MonadIO
import qualified Data.ByteString as ByteString
import qualified Data.Foldable as Foldable
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Codec.Card as Card
import qualified Parun.Codec.Printing as Printing
import qualified Parun.Codec.Schema as Schema
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.JsonCodec.CommonSpec as CommonSpec
import qualified Parun.JsonSchema.Define as Define
import qualified Parun.JsonSchema.Validate as Validate
import qualified Parun.Registry as Registry
import qualified Parun.Scenario.Load as Load
import qualified Parun.Spec as Spec
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Printing as Printing

spec :: (Stack.HasCallStack, MonadIO.MonadIO n) => Spec.Spec IO n -> DataRoot.DataRoot -> n ()
spec s dataRoot = Spec.describe s "Parun.Cards" $ do
  -- Listed, not parsed: each case reads its own file, so building the test
  -- tree decodes nothing and a narrow -p pays for no corpus parse.
  let root = Registry.rootIn dataRoot
  paths <- MonadIO.liftIO (Registry.listRoot root)

  -- The emitted document rooted at the card branch, so a defect reports the
  -- card's own failures rather than a failed one-of (Parun.Codec.Schema).
  let schema = Schema.document {Define.root = Schema.card}

  -- One committed file of each format matches the emitted document and not
  -- the other format's branch, and stops matching once the key its own root
  -- requires is dropped.
  Spec.it s "schema" $ do
    let parsed path = do
          bytes <- ByteString.readFile path
          pure (Encoding.Extra.decodeUtf8 bytes >>= Common.parse)
        without key value = case value of
          Value.Object o -> Value.Object (Object.MkObject (filter ((/= Text.pack key) . String.unwrap . Pair.name) (Object.unwrap o)))
          _ -> value
        valid = Foldable.null . Validate.validate Schema.document
    card <- parsed (root <> "/goblin-piker.json")
    scenario <- parsed (Load.rootIn dataRoot <> "/activate/arni-brokenbrow-boasts-alone-to-base-power-one.json")
    Spec.assertEqWith s "a card and a scenario match" (fmap valid card, fmap valid scenario) (Right True, Right True)
    Spec.assertEqWith s "neither matches the other's branch" (fmap (Validate.validate Schema.document {Define.root = Schema.scenario}) card == Right [], fmap (Validate.validate Schema.document {Define.root = Schema.card}) scenario == Right []) (False, False)
    Spec.assertEqWith s "a card without faces and a scenario without a description do not" (fmap (valid . without "faces") card, fmap (valid . without "description") scenario) (Right False, Right False)

  -- Held packed: the cases hold every path until they run.
  Foldable.for_ (fmap Text.pack paths) $ \path ->
    path `seq` Spec.it s (Text.unpack (Text.dropEnd (Foldable.length (".json" :: String)) (Text.takeWhileEnd (/= '/') path))) $ do
      checkFile s root schema (Text.unpack path)

checkFile :: (Stack.HasCallStack) => Spec.Spec IO n -> FilePath -> Define.Document -> FilePath -> IO ()
checkFile s root schema path = do
  -- Read as bytes and decoded as UTF-8 explicitly, for the reason
  -- Parun.Registry.parseCard is: Data.Text.IO.readFile decodes using the locale
  -- encoding, which is ASCII under LC_ALL=C, so this would otherwise die on
  -- khabal-ghoul.json's "á". Not parseCard alone -- this case wants the decoded
  -- JSON value to compare against, not only a Card.
  bytes <- ByteString.readFile path
  case Encoding.Extra.decodeUtf8 bytes of
    Left err -> Spec.assertFailure s (path <> ": " <> Text.unpack err)
    Right contents ->
      case Common.parse contents of
        Left err -> Spec.assertFailure s (path <> ": " <> Text.unpack err)
        Right value -> do
          -- Every committed file matches the schema `parun schema` publishes.
          -- Asserted BEFORE the decode and re-encoding below, which would
          -- otherwise absorb a schema defect and report itself instead.
          Spec.assertEqWith s (path <> ": schema") (Validate.validate schema value) []
          -- What Registry.parseCard answers, of the value already parsed.
          case Codec.decode Card.codec value of
            Left err -> Spec.assertFailure s (path <> ": " <> Text.unpack err)
            Right card -> do
              let p = Printing.ofCard card
              -- The file lives where Registry.filedAs says a card with these
              -- faces is filed.
              Spec.assertEqWith s (path <> ": filed as") path (Registry.cardPath root (Registry.filedAs card))
              -- The loader reads everything the file says and invents nothing.
              -- Compared up to key order and whitespace, which are not part of
              -- the contract. Where they differ, the paths that do come first, so a
              -- failure names the field rather than printing both cards whole.
              let encoded = Codec.encode Printing.codec p
                  (written, read') = (CommonSpec.sortKeys encoded, CommonSpec.sortKeys value)
              Monad.unless (written == read') $ do
                Spec.assertEqWith s (path <> ": re-encoded, then on file") (differences "$" encoded value) []
                Spec.assertEqWith s path written read'
              -- And the other way: the printing's encoding decodes back to it,
              -- straight and through the text it renders to, which needs no decode
              -- of its own where it parses back to the encoding.
              Spec.assertEqWith s (path <> ": round trip") (Codec.decode Printing.codec encoded) (Right p)
              let reread = Common.parse (Common.render encoded)
              Monad.unless (reread == Right encoded) $
                Spec.assertEqWith s (path <> ": round trip through text") (reread >>= Codec.decode Printing.codec) (Right p)

-- | Where two JSON values part, as (path, left, right) with each side rendered;
-- Nothing is a side lacking the path. Objects are compared by key, arrays by
-- index.
differences :: String -> Value.Value -> Value.Value -> [(String, Maybe Text.Text, Maybe Text.Text)]
differences at left right =
  let side path ma mb = case (ma, mb) of
        (Just a, Just b) -> differences path a b
        _ -> [(path, fmap Common.render ma, fmap Common.render mb)]
   in case (left, right) of
        (Value.Object l, Value.Object r) ->
          let fields o = fmap (\f -> (Text.unpack (String.unwrap (Pair.name f)), Pair.value f)) (Object.unwrap o)
              ls = fields l
              rs = fields r
           in Foldable.concatMap (\k -> side (at <> "." <> k) (lookup k ls) (lookup k rs)) (Set.toList (Set.fromList (fmap fst (ls <> rs))))
        (Value.Array l, Value.Array r) ->
          let ls = Array.unwrap l
              rs = Array.unwrap r
              index i = Maybe.listToMaybe . drop i
           in Foldable.concatMap (\i -> side (at <> "[" <> show i <> "]") (index i ls) (index i rs)) [0 .. max (Foldable.length ls) (Foldable.length rs) - 1]
        _ -> if left == right then [] else [(at, Just (Common.render left), Just (Common.render right))]
