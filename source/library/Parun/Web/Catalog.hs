{-# LANGUAGE Safe #-}

-- | What a card sheet reads of the pool, whatever holds it.
module Parun.Web.Catalog where

import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.PrintingIdentity as PrintingIdentity
import qualified Parun.Types.Rarity as Rarity

data Catalog e = MkCatalog
  { -- | The card of a name, if there is one, or why the pool can't say.
    cardNamed :: CardName.CardName -> Either e (Maybe Card.Card),
    -- | How rare a printing is, if known.
    rarityOf :: PrintingIdentity.PrintingIdentity -> Maybe Rarity.Rarity
  }
