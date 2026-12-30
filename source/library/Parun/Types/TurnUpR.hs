{-# LANGUAGE Safe #-}

module Parun.Types.TurnUpR where

import qualified Parun.Types.Cost as Cost
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.TurnUpProcedure as TurnUpProcedure
import qualified Parun.Types.TurnUpRewrite as TurnUpRewrite

-- | CR 614.1e: which permanents being turned face up are intercepted, and how that is rewritten.
data TurnUpR ability effect = MkTurnUpR
  { matching :: Filter.Filter Keyword.Keyword,
    -- | CR 708.7: the procedure the row is conditional on; Nothing for every road up.
    --
    -- Only a rule states one: Parun.Engine.Keyword.mintedReplacementsFor mints
    -- it for megamorph (CR 702.37b), and Parun.CardSpec holds that no printing
    -- does.
    requiring :: Maybe TurnUpProcedure.TurnUpProcedure,
    -- | CR 702.37b: the cost that procedure must have paid, engine-baked likewise; Nothing for any.
    paying :: Maybe (Cost.Cost Keyword.Keyword),
    rewrite :: TurnUpRewrite.TurnUpRewrite ability effect
  }
  deriving (Eq, Ord, Show)
