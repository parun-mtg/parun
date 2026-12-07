{-# LANGUAGE CPP #-}
{-# LANGUAGE Safe #-}

-- | The functions the page calls; a reactor module has no main.
module Exports where

#if __GLASGOW_HASKELL__ >= 1000
import qualified GHC.Stack as Stack
#endif
import qualified Parun.Browser.Shell

foreign export javascript "start" start :: IO ()

-- | The web client: its home screen, or the scenario the page names. The page
-- calls it with no stack to pass on. Only GHC 10 has
-- 'Stack.withEmptyCallStack'; the 9.10 build that systems other than
-- x86_64-linux fall back to (flake.nix) defaults the stack instead.
start :: IO ()
#if __GLASGOW_HASKELL__ >= 1000
start = Stack.withEmptyCallStack Parun.Browser.Shell.start
#else
start = Parun.Browser.Shell.start
#endif
