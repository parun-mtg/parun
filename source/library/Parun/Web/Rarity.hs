{-# LANGUAGE Safe #-}

-- | How rare a card is, as every screen that says so marks it.
module Parun.Web.Rarity where

import qualified Data.Text as Text
import qualified Parun.Types.Rarity as Rarity
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html

-- | A rarity's letter, its word its name and tooltip, tinted as CR 206.2
-- colours the expansion symbol; nothing where none is known.
mark :: Maybe Rarity.Rarity -> [Html.Html msg]
mark = foldMap $ \rarity ->
  let (letter, word) = named rarity
   in [Element.el "span" ["rarity", "rarity-" <> letter] [Element.attr "role" (Text.pack "img"), Element.attr "aria-label" (Text.pack word), Element.attr "title" (Text.pack word)] [Element.string letter]]

-- | A rarity's letter and its word.
named :: Rarity.Rarity -> (String, String)
named rarity = case rarity of
  Rarity.MkCommon -> ("C", "Common")
  Rarity.MkUncommon -> ("U", "Uncommon")
  Rarity.MkRare -> ("R", "Rare")
  Rarity.MkMythic -> ("M", "Mythic rare")
  Rarity.MkSpecial -> ("S", "Special")
