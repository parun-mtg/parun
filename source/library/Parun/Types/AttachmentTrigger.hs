{-# LANGUAGE Safe #-}

module Parun.Types.AttachmentTrigger where

import qualified Parun.Types.AttachDirection as AttachDirection
import qualified Parun.Types.AttachmentEnd as AttachmentEnd
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 701.3a / 701.3d: an attachment link was made or broken.
data AttachmentTrigger = MkAttachmentTrigger
  { -- | Which end of the link the bearer is, compared by id, or neither.
    end :: AttachmentEnd.AttachmentEnd,
    direction :: AttachDirection.AttachDirection,
    -- | The OTHER end (the host, for a Neither end), by last known information (CR 608.2h).
    other :: Filter.Filter Keyword.Keyword
  }
  deriving (Eq, Ord, Show)
