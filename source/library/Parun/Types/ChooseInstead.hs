{-# LANGUAGE Safe #-}

module Parun.Types.ChooseInstead where

import qualified Parun.Types.Condition as Condition

-- | CR 700.2's instruction replaced while a condition holds: `ordinary` is the
-- printed instruction, `instead` the one that replaces it.
data ChooseInstead selection = MkChooseInstead
  { -- | Nothing where the chooser may follow either, the modes chosen saying which.
    --
    -- Never in card data: Parun.AbilitySlotLintSpec's "every instruction
    -- replaced by another says when".
    condition :: Maybe Condition.Condition,
    ordinary :: selection,
    instead :: selection
  }
  deriving (Eq, Ord, Show)

instance Functor ChooseInstead where
  fmap f x = x {ordinary = f (ordinary x), instead = f (instead x)}

instance Foldable ChooseInstead where
  foldMap f x = f (ordinary x) <> f (instead x)
