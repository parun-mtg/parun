-- | Random bytes from @getentropy@, on WASI, which has no device files.
module Parun.Entropy.Draw where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Bits as Bits
import qualified Data.ByteString as ByteString
import qualified Data.Text as Text
import qualified Foreign.C.Types as CTypes
import qualified Foreign.Marshal.Alloc as Alloc
import qualified Foreign.Ptr as Ptr
import qualified Parun.Exceptions.EntropyUnavailable as EntropyUnavailable

-- | This many bytes from @getentropy@, or
-- 'EntropyUnavailable.EntropyUnavailable' thrown.
draw :: Int -> IO ByteString.ByteString
draw count = do
  width <- case Bits.toIntegralSized count of
    Nothing -> Exception.throwIO (EntropyUnavailable.MkEntropyUnavailable (Text.pack ("cannot ask getentropy for " <> show count <> " bytes")))
    Just w -> pure w
  Alloc.allocaBytes count $ \buffer -> do
    status <- getEntropy buffer width
    Monad.unless (status == 0) $
      Exception.throwIO (EntropyUnavailable.MkEntropyUnavailable (Text.pack ("getentropy returned " <> show status)))
    ByteString.packCStringLen (Ptr.castPtr buffer, count)

foreign import ccall unsafe "getentropy"
  getEntropy :: Ptr.Ptr CTypes.CUChar -> CTypes.CSize -> IO CTypes.CInt
