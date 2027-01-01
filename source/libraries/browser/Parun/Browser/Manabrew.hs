{-# LANGUAGE Safe #-}

-- | Parun as a Manabrew engine (Parun.Web.Manabrew.Host), behind the module
-- @source/web/manabrew.js@ wraps its calls in. It loads once the data is
-- mounted, after which every call answers at once.
module Parun.Browser.Manabrew where

import qualified Control.Exception as Exception
import qualified Data.ByteString as ByteString
import qualified Data.Functor.Identity as Identity
import qualified Data.IORef as IORef
import qualified Data.Map.Strict as Map
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Browser as Browser
import qualified Parun.Legality as Legality
import qualified Parun.Registry as Registry
import qualified Parun.Trustworthy.Wasm as Prim
import qualified Parun.Web.Manabrew.Host as Host

-- | A JavaScript function of a call's method and arguments (load).
type Caller = Prim.JSVal

-- | The engine over the mounted data, as the function its calls go through: as
-- Host.exchange takes and gives them.
load :: (Stack.HasCallStack) => IO Caller
load = do
  bundles <- traverse ByteString.readFile (Registry.bundlePaths Browser.dataRoot)
  let files = Registry.readBundles root bundles
      several = fmap (fmap Registry.parseCard) (Registry.readBundles root (take 1 bundles))
      root = Registry.rootIn Browser.dataRoot
      loaded = fmap (fmap Registry.parseCard) files
      characteristics = fmap (fmap Registry.parseCharacteristics) files
  built <- Registry.bundledRegistry Browser.dataRoot loaded
  names <- Legality.shippedFormats Browser.dataRoot
  read' <- traverse (Legality.loadFormat (Legality.formatsRoot Browser.dataRoot)) names
  hostRef <-
    IORef.newIORef
      Host.MkHost
        { Host.registry = Registry.withCharacteristics root several loaded characteristics built,
          Host.formats = Map.fromList $ do
            (name, Just (Right format)) <- zip names read'
            pure (name, format),
          Host.match = Nothing,
          Host.unread = fmap snd characteristics
        }
  let text = Text.pack . Prim.fromJSString
  wrap $ \method args -> do
    host <- IORef.readIORef hostRef
    let (answer, next) = Identity.runIdentity (Host.exchange host (text method) (text args))
    -- An answer that throws leaves the host as it was.
    _ <- Exception.evaluate (Text.length answer)
    IORef.writeIORef hostRef next
    pure (Prim.toJSString (Text.unpack answer))

foreign import javascript "wrapper sync"
  wrap :: (Prim.JSString -> Prim.JSString -> IO Prim.JSString) -> IO Caller
