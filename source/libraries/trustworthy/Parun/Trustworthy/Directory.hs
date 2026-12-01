{-# LANGUAGE Trustworthy #-}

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
  )
where

import qualified System.Directory as Directory
