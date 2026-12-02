-- | Random bytes from the operating system's cryptographically secure
-- generator. 'Draw.draw' is per platform, picked by @parun.cabal@.
module Parun.Entropy where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.ByteString as ByteString
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Entropy.Draw as Draw
import qualified Parun.Exceptions.EntropyUnavailable as EntropyUnavailable
import qualified Parun.Extra.Exception as Exception.Extra

-- | How many bytes 'seed' draws: a ChaCha20 key's 256 bits.
size :: Int
size = 32

-- | 'size' random bytes, or 'EntropyUnavailable.EntropyUnavailable' thrown.
seed :: (Stack.HasCallStack) => IO ByteString.ByteString
seed = do
  bytes <- Draw.draw size
  Monad.when (ByteString.length bytes /= size) $
    Exception.Extra.throw (EntropyUnavailable.MkEntropyUnavailable (Text.pack ("drew " <> show (ByteString.length bytes) <> " bytes of " <> show size)))
  pure bytes
