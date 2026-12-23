{-# LANGUAGE Safe #-}

module Parun.Types.OpenSearch where

import qualified Data.Set as Set
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId

-- | CR 701.23h: a search of a library not shuffled since, which the same
-- player's next search instruction of that library continues.
data OpenSearch = MkOpenSearch
  { searcher :: PlayerId.PlayerId,
    owner :: PlayerId.PlayerId,
    -- | CR 701.23f: the cards of the library an effect had the search look
    -- through in place of the whole, or 'Nothing' for all of it.
    portion :: Maybe (Set.Set ObjectId.ObjectId),
    -- | The cards the search has found so far, which it can't find again.
    found :: Set.Set ObjectId.ObjectId
  }
  deriving (Eq, Ord, Show)
