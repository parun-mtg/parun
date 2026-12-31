{-# LANGUAGE Safe #-}

module Parun.Types.NameLikeness where

import qualified Parun.Types.ObjectRef as ObjectRef

-- | CR 201.4a: which object a card must be like for its name to be chosen,
-- read as the choice is made.
data NameLikeness
  = -- | CR 202.1: "with an identical mana cost".
    SameManaCost ObjectRef.ObjectRef
  | -- | CR 202.3: "with the same mana value".
    SameManaValue ObjectRef.ObjectRef
  deriving (Eq, Ord, Show)

-- | The object it is measured by.
objectOf :: NameLikeness -> ObjectRef.ObjectRef
objectOf likeness = case likeness of
  SameManaCost ref -> ref
  SameManaValue ref -> ref
