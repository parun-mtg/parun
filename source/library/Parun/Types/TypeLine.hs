{-# LANGUAGE Safe #-}

module Parun.Types.TypeLine where

import qualified Data.Set as Set
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype

data TypeLine = MkTypeLine
  { supertypes :: Set.Set Supertype.Supertype,
    types :: Set.Set CardType.CardType,
    -- | In printed order (CR 205.3a), each once; every rule reads them as a set.
    subtypes :: [Subtype.Subtype]
  }
  deriving (Eq, Ord, Show)

-- | CR 114.3 / 114.5: no types at all, what an emblem's face carries. A face
-- reaches this only by leaving the field out, which Parun.CardSpec's lint holds
-- to emblems.
empty :: TypeLine
empty =
  MkTypeLine
    { supertypes = Set.empty,
      types = Set.empty,
      subtypes = []
    }
