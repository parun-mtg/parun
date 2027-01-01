{-# LANGUAGE Safe #-}

module Parun.Types.Supertype where

import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.UnlistedSupertype as UnlistedSupertype

-- | CR 205.4a
data Supertype
  = -- | One CR 205.4a's list names.
    Listed ListedSupertype.ListedSupertype
  | -- | One only a card names.
    Unlisted UnlistedSupertype.UnlistedSupertype
  deriving (Eq, Ord, Show)

-- | Every supertype a card can print.
every :: [Supertype]
every = fmap Listed [minBound ..] <> fmap Unlisted [minBound ..]

-- | The constructor's name, which is what card JSON writes. No name is in both
-- enums (Parun.Codec.SupertypeSpec).
name :: Supertype -> String
name supertype = case supertype of
  Listed x -> show x
  Unlisted x -> show x
