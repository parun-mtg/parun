{-# LANGUAGE Safe #-}

module Parun.Types.ShortcutAnswer where

import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.PromptKind as PromptKind
import qualified Parun.Types.Response as Response
import qualified Parun.Types.ShortcutPick as ShortcutPick

-- | CR 733.2a: one answer in the sequence a shortcut repeats.
data ShortcutAnswer = MkShortcutAnswer
  { -- | Whose choice it was.
    player :: !PlayerId.PlayerId,
    -- | What they were asked.
    kind :: !PromptKind.PromptKind,
    response :: !Response.Response,
    -- | What `response` picked, where it is an index into what was offered.
    pick :: !(Maybe ShortcutPick.ShortcutPick)
  }
  deriving (Eq, Ord, Show)
