{-# LANGUAGE Safe #-}

module Parun.Types.TextBoxPrint where

import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Types.PrintingMark as PrintingMark

-- | What a printing puts in a text box beside rules text, which goes where the
-- text box goes (Phoebe, Head of S.N.E.A.K.'s rulings). Joined, several text
-- boxes are as one.
data TextBoxPrint = MkTextBoxPrint
  { -- | CR 207.2: its flavor and reminder text.
    marks :: Set.Set PrintingMark.PrintingMark,
    -- | CR 207.3: its watermarks, more than one only where text boxes joined.
    watermarks :: Set.Set Text.Text
  }
  deriving (Eq, Ord, Show)

instance Semigroup TextBoxPrint where
  MkTextBoxPrint m w <> MkTextBoxPrint n x = MkTextBoxPrint (m <> n) (w <> x)

instance Monoid TextBoxPrint where
  mempty = MkTextBoxPrint Set.empty Set.empty
