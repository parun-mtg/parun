{-# LANGUAGE Trustworthy #-}
-- A wrapper is inferred Unsafe by design. With -Wsafe off, -Wtrustworthy-safe
-- flags one whose module has since turned Safe.
{-# OPTIONS_GHC -Wno-safe -Wno-unsafe #-}

-- | The filesystem operations Parun uses from @System.Directory@, which its
-- package does not mark Safe. Trustworthy because each is an ordinary 'IO'
-- action on paths, breaking neither type safety nor module abstraction.
module Parun.Trustworthy.Directory
  ( Directory.createDirectoryIfMissing,
    Directory.doesDirectoryExist,
    Directory.doesFileExist,
    Directory.getTemporaryDirectory,
    Directory.listDirectory,
    Directory.removeDirectoryRecursive,
    Directory.removeFile,
    Directory.removePathForcibly,
    Directory.renameFile,
  )
where

import qualified System.Directory as Directory
