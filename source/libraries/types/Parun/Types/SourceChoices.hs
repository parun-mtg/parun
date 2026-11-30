{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.SourceChoices where

import qualified Data.Data as Data
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Map.Strict as Map
import qualified Data.Set as Set
import qualified Numeric.Natural as Natural
import qualified Parun.Types.Acquisition as Acquisition
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.Color as Color
import qualified Parun.Types.ObjectId as ObjectId
import qualified Parun.Types.PlayerId as PlayerId
import qualified Parun.Types.Subtype as Subtype

-- | CR 607.2d: what a source had chosen, as a stored effect bakes it when it
-- begins (CR 608.2h, Parun.Types.ActivePlayerEffect.choices).
data SourceChoices = MkSourceChoices
  { -- | CR 201.4: the chosen card names, keyed by who chose each.
    names :: Map.Map PlayerId.PlayerId (Set.Set CardName.CardName),
    -- | CR 105.2: the chosen colours.
    colors :: Set.Set Color.Color,
    -- | CR 205.3: the chosen subtypes, in the order chosen.
    subtype :: Maybe (NonEmpty.NonEmpty Subtype.Subtype),
    -- | CR 205.2a: the chosen card type.
    cardType :: Maybe CardType.CardType,
    -- | CR 607.2d: the last chosen number.
    number :: Maybe Natural.Natural,
    -- | CR 607.5: the acquisition of the source's abilities these belong to,
    -- under which Parun.Engine.SourceContext.framedWith reads its entrants too.
    acquisition :: Acquisition.Acquisition,
    -- | CR 603.7 / 608.2c: the resolving spell or ability that created the
    -- delayed ability baking these, whose entrants alone it reads ("this
    -- way"); Nothing for every other reader, which reads them all.
    resolution :: Maybe ObjectId.ObjectId
  }
  deriving (Data.Data, Eq, Ord, Show)
