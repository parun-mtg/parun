{-# LANGUAGE Safe #-}

-- | The facts of the decks parun ships, as script/deck-facts.js asks for them
-- while the web client is built, its data mounted as the client mounts it.
module Parun.Browser.DeckFacts where

import qualified Data.ByteString as ByteString
import qualified Data.Map.Lazy as LazyMap
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Browser as Browser
import qualified Parun.Decks as Decks
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Legality as Legality
import qualified Parun.Registry as Registry
import qualified Parun.Trustworthy.Wasm as Prim
import qualified Parun.Web.DeckFacts as DeckFacts
import qualified Parun.Web.Lobby as Lobby

-- | DeckFacts.pack's bundle, a JavaScript string: a foreign export may not say
-- JSString, whose constructor is not in scope.
type Packed = Prim.JSVal

packed :: (Stack.HasCallStack) => IO Packed
packed = do
  (registry, loaded, _) <- Registry.loadBundled Browser.dataRoot
  checks <- Registry.loadLegalityBundle (Registry.legalityBundlePath Browser.dataRoot) >>= Legality.builtChecks Browser.dataRoot
  let deckRoot = Decks.rootIn Browser.dataRoot
      facts = DeckFacts.factsOf (Registry.rootIn Browser.dataRoot) (LazyMap.fromList loaded) registry checks
  files <- Lobby.playableIn deckRoot <$> Decks.listRoot deckRoot
  texts <- traverse (fmap Encoding.Extra.decodeUtf8Lenient . ByteString.readFile) files
  asValue (Prim.toJSString (Text.unpack (DeckFacts.pack (fmap facts texts))))

foreign import javascript unsafe "$1"
  asValue :: Prim.JSString -> IO Packed
