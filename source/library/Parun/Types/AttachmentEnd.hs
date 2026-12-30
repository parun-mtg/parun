{-# LANGUAGE Safe #-}

module Parun.Types.AttachmentEnd where

import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | CR 701.3: which end of an attachment link the bearer of a trigger is.
data AttachmentEnd
  = -- | The permanent attached to.
    Host
  | -- | The permanent doing the attaching.
    Attachment
  | -- | CR 603.2: neither; the Filter admits the attachment.
    Neither (Filter.Filter Keyword.Keyword)
  deriving (Eq, Ord, Show)
