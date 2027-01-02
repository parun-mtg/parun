{-# LANGUAGE Safe #-}

module Parun.Types.TokenR where

import qualified Parun.Types.Scaling as Scaling
import qualified Parun.Types.TokenPattern as TokenPattern
import qualified Parun.Types.TokenPlus as TokenPlus

-- | Which token creations are intercepted, how the number created is scaled,
-- and what is created alongside or in place of them.
data TokenR card effect = MkTokenR
  { matching :: TokenPattern.TokenPattern,
    -- | Nothing leaves the count alone.
    scaling :: Maybe Scaling.Scaling,
    -- | CR 614.1a: a lot put in the same creation event, so a later CR 616.1 row scales it too.
    plus :: Maybe (TokenPlus.TokenPlus card effect),
    -- | CR 616.1b: create them under the row's controller's control; who creates them stands.
    underYourControl :: Bool,
    -- | CR 614.1a: "you may instead", asked of the row's controller as it applies.
    optional :: Bool
  }
  deriving (Eq, Ord, Show)
