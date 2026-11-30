{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.DestructionR where

import qualified Data.Data as Data
import qualified Parun.Types.DestructionRewrite as DestructionRewrite
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.Keyword as Keyword

-- | The payload of Parun.Types.ReplacementEffect's DestructionR arm: which
-- permanent's destruction is intercepted, and what happens instead. Parametric
-- in the EFFECT for Parun.Types.DestructionRewrite's RunEffects.
data DestructionR effect = MkDestructionR
  { -- | CR 614.1a: the printed subject (Pyramids' "target land"). Nothing is
    -- the subject the rewrite's own rule names (Parun.Engine.Replacement.scopes).
    matching :: Maybe (Filter.Filter Keyword.Keyword),
    rewrite :: DestructionRewrite.DestructionRewrite effect
  }
  deriving (Data.Data, Eq, Ord, Show)
