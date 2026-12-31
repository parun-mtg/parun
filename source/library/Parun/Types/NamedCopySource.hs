{-# LANGUAGE Safe #-}

module Parun.Types.NamedCopySource where

import qualified Data.List.NonEmpty as NonEmpty
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.FromReference as FromReference
import qualified Parun.Types.ObjectRef as ObjectRef

-- | Where the names of the copies come from (CR 707.13).
data NamedCopySource
  = -- | One of these names not yet chosen for the source, its controller choosing (Garth One-Eye).
    Unchosen (NonEmpty.NonEmpty CardName.CardName)
  | -- | CR 201.4a: a name of a reference card the filter admits, its controller choosing.
    Choosing FromReference.FromReference
  | -- | CR 108.1: distinct reference cards the filter admits, chosen at random.
    AtRandom FromReference.FromReference
  | -- | CR 202.1 / 608.2h: for each object, random distinct cards of its mana cost, if it has one.
    SameManaCostAs ObjectRef.ObjectRef FromReference.FromReference
  deriving (Eq, Ord, Show)
