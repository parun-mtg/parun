{-# LANGUAGE Safe #-}

-- | The functions the page calls; a reactor module has no main.
module Exports where

import qualified GHC.Stack as Stack
import qualified Parun.Browser.Shell

foreign export javascript "start" start :: IO ()

-- | The web client: its home screen, or the scenario the page names. The page
-- calls it with no stack to pass on; only the Wasm build, on GHC 10, has
-- 'Stack.withEmptyCallStack'.
start :: IO ()
start = Stack.withEmptyCallStack Parun.Browser.Shell.start
