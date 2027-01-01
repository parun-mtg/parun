{-# LANGUAGE Safe #-}

module Parun.Types.SpecializeInto where

import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.ObjectRef as ObjectRef

-- | Alchemy's "perpetually specializes" and "unspecializes", digital-only.
data SpecializeInto = MkSpecializeInto
  { ref :: ObjectRef.ObjectRef,
    -- | The card it becomes; Nothing is the one it was before it specialized.
    form :: Maybe CardName.CardName
  }
  deriving (Eq, Ord, Show)
