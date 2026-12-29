{-# LANGUAGE Safe #-}

-- CR 208.2's printed star: substituting the value a characteristic-defining
-- ability supplies into a box, and asking whether a box holds one. A module of
-- its own to break a cycle: Parun.Engine.Card asks both, and
-- Parun.Engine.Quantity reads a board and so sits above it.
module Parun.Engine.Star where

import qualified Data.Foldable as Foldable
import qualified Data.Functor.Identity as Identity
import qualified Parun.Engine.Children as Children
import qualified Parun.Types.Quantity as Quantity

-- CR 208.2: resolve a printed star to the quantity a characteristic-defining
-- ability supplies, recursing through a calculation's operands so 1+* becomes
-- 1+<the count>.
--
-- No descent into a count's per-member number or a payload aimed elsewhere:
-- each reads against another object, where a star would be that object's box
-- and not this one's.
substituteStar :: Quantity.Quantity -> Quantity.Quantity -> Quantity.Quantity
substituteStar star quantity = case quantity of
  Quantity.Star -> star
  _ -> Identity.runIdentity (Children.quantityChildren Children.leaves {Children.term = Identity.Identity . substituteStar star} quantity)

-- Does a printed box hold CR 208.2's star anywhere inside it? A calculation is
-- descended, so *+1 is a star box: proved by the scenario
-- consuming-blob-ooze-token-keeps-its-star-plus-one-box.
--
-- It separates a star, kept because CR 208.2's value arrives at layer 7a, from
-- a computed box, settled as the token is created (CR 111.3).
containsStar :: Quantity.Quantity -> Bool
containsStar quantity = case quantity of
  Quantity.Star -> True
  Quantity.Arithmetic arithmetic -> Foldable.any containsStar arithmetic
  Quantity.AtMost atMost -> Foldable.any containsStar atMost
  -- No descent into a Count, nor into AgainstSlot or AgainstExiledPile:
  -- CR 208.2a's star is a printed box's own symbol, and each of those three
  -- reads its payload against ANOTHER object, where a star would be that
  -- object's box and not this one's.
  _ -> False
