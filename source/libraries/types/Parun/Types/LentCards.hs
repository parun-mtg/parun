{-# LANGUAGE DeriveDataTypeable #-}

module Parun.Types.LentCards where

import qualified Data.Data as Data

-- | Where Parun.Types.CardAbilities walks for the cards lending their
-- abilities (CR 613.1f).
data LentCards
  = -- | CR 406: each card in exile (Myr Welder, Mairsil, the Pretender).
    InExile
  | -- | CR 401.5: the top card of the library of the effect's controller, while
    -- it is shown (Conspicuous Snoop).
    TopOfYourLibrary
  | -- | CR 404: each card in every graveyard (Mirran Safehouse).
    InGraveyards
  | -- | CR 403.3: each permanent on the battlefield (Manascape Refractor).
    OnTheBattlefield
  deriving (Bounded, Data.Data, Enum, Eq, Ord, Show)
