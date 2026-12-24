{-# LANGUAGE Safe #-}

module Parun.Types.AttachBound where

import qualified Parun.Types.SlotName as SlotName

-- | CR 701.3: attach each object bound in `subject` to what `destination` names:
-- a target the card declared (Sigarda's Aid), or the token an earlier
-- instruction made, the attachment's controller picking among several (CR 301.5c;
-- Nahiri, the Lithomancer).
data AttachBound = MkAttachBound
  { subject :: SlotName.SlotName,
    destination :: SlotName.SlotName
  }
  deriving (Eq, Ord, Show)
