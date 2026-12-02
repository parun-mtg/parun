-- | Random bytes from @BCryptGenRandom@, on Windows.
module Parun.Entropy.Draw where

import qualified Control.Exception as Exception
import qualified Control.Monad as Monad
import qualified Data.Bits as Bits
import qualified Data.ByteString as ByteString
import qualified Data.Int as Int
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified Foreign.Marshal.Alloc as Alloc
import qualified Foreign.Ptr as Ptr
import qualified GHC.Stack as Stack
import qualified Parun.Exceptions.EntropyUnavailable as EntropyUnavailable
import qualified Parun.Extra.Exception as Exception.Extra

-- | This many bytes from @BCryptGenRandom@, or
-- 'EntropyUnavailable.EntropyUnavailable' thrown.
draw :: (Stack.HasCallStack) => Int -> IO ByteString.ByteString
draw count = do
  width <- case Bits.toIntegralSized count of
    Nothing -> Exception.Extra.throw (EntropyUnavailable.MkEntropyUnavailable (Text.pack ("cannot ask BCryptGenRandom for " <> show count <> " bytes")))
    Just w -> pure w
  Alloc.allocaBytes count $ \buffer -> do
    status <- bCryptGenRandom Ptr.nullPtr buffer width systemPreferredRng
    Monad.unless (status == 0) $
      Exception.Extra.throw (EntropyUnavailable.MkEntropyUnavailable (Text.pack ("BCryptGenRandom returned NTSTATUS " <> show status)))
    ByteString.packCStringLen (Ptr.castPtr buffer, count)

-- | BCRYPT_USE_SYSTEM_PREFERRED_RNG: no algorithm handle, the system's own
-- generator.
systemPreferredRng :: Word.Word32
systemPreferredRng = 2

foreign import ccall unsafe "BCryptGenRandom"
  bCryptGenRandom :: Ptr.Ptr () -> Ptr.Ptr Word.Word8 -> Word.Word32 -> Word.Word32 -> IO Int.Int32
