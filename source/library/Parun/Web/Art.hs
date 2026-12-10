{-# LANGUAGE Safe #-}

-- | A tile's stand-in for card art: an abstract picture drawn from a card's
-- name alone, so every copy of a card draws the same one and two cards of
-- one colour and type line still look apart. It is shape only, in the
-- tile's own colour: hue would read as the card's colours (CR 105.2).
module Parun.Web.Art where

import qualified Data.Char as Char
import qualified Data.Text as Text
import qualified Data.Word as Word
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Extra.Word64 as Word64
import qualified Parun.Web.Element as Element
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Mana as Mana

-- | A mark the picture draws, in the picture's 92 by 64 box.
data Shape
  = -- | A circle by its centre and radius.
    MkCircle (Double, Double) Double
  | -- | A polygon by its corners in order.
    MkPolygon [(Double, Double)]
  deriving (Eq, Ord, Show)

-- | What a picture is made of, drawn in this order: a tinted region, one
-- large shape over it, and a few small marks.
data Picture = MkPicture
  { field :: Shape,
    form :: Shape,
    scatter :: [Shape]
  }
  deriving (Eq, Ord, Show)

-- | The hash a name's picture draws from: Word64.combine folded over its
-- code points, stable across builds, unlike a salted hash.
seed :: Text.Text -> Word.Word64
seed = Text.foldl' (\h c -> Word64.combine h (Natural.toWord64Saturating (Int.toNaturalSaturating (Char.ord c)))) 0

-- | A seed's draw number index, below bound (at least 1).
draw :: Word.Word64 -> Natural.Natural -> Natural.Natural -> Natural.Natural
draw s index bound = mod (Word64.toNatural (Word64.combine s (Natural.toWord64Saturating index))) (max 1 bound)

-- | The picture of a card by its name, covering the element it is in.
art :: Text.Text -> Html.Html msg
art name =
  let p = picture name
      layer cls shapes = Element.el "g" [cls] [] (fmap shape shapes)
   in Element.el
        "svg"
        ["art"]
        [ Element.attr "viewBox" (Text.pack "0 0 92 64"),
          Element.attr "preserveAspectRatio" (Text.pack "xMidYMid slice"),
          Element.attr "aria-hidden" (Text.pack "true")
        ]
        [layer "field" [field p], layer "form" [form p], layer "scatter" (scatter p)]

shape :: Shape -> Html.Html msg
shape s = case s of
  MkCircle (x, y) r -> Element.el "circle" [] [Mana.number "cx" x, Mana.number "cy" y, Mana.number "r" r] []
  MkPolygon corners ->
    let point (x, y) = Mana.decimal x <> Text.pack "," <> Mana.decimal y
     in Element.el "polygon" [] [Element.attr "points" (Text.unwords (fmap point corners))] []

-- | A name's picture. Each feature reads its own draws (draw), so a change
-- to one never moves another; Parun.Web.ArtSpec pins pictures that must
-- never change.
picture :: Text.Text -> Picture
picture name =
  let s = seed name
      at index bound = Natural.toDouble (draw s index bound)
      degrees d = d * pi / 180
      region = case draw s 0 4 of
        0 -> MkPolygon [(0, 20 + at 1 30), (92, 20 + at 2 30), (92, 64), (0, 64)]
        1 -> MkPolygon [(0, 64), (92, at 1 40), (92, 64)]
        2 -> MkPolygon [(20 + at 1 50, 0), (92, 0), (92, 64), (at 2 60, 64)]
        _ -> MkCircle (at 1 92, 64) (32 + at 2 20)
      large = outline (draw s 3 outlines) (20 + at 4 52, 16 + at 5 32) (18 + at 6 14) (degrees (at 7 8 * 11))
      mark k =
        let base = 11 + 3 * k
            centre = (at base 92, at (base + 1) 64)
            size = 3 + at (base + 2) 5
         in case draw s 8 3 of
              0 -> outline (draw s 9 outlines) centre size 0
              1 -> MkCircle centre (size / 2)
              _ -> let (x, y) = centre in MkPolygon [(x, y), (x + size * 1.6, y), (x + size * 1.6, y + 2), (x, y + 2)]
   in MkPicture {field = region, form = large, scatter = fmap mark [0 .. 2 + draw s 10 4]}

-- | How many outlines there are to draw.
outlines :: Natural.Natural
outlines = 8

-- | An outline by its number below outlines, centre, radius and turn in
-- radians: a circle, square, diamond, triangle, pentagon, hexagon, or a
-- star of five or eight points.
outline :: Natural.Natural -> (Double, Double) -> Double -> Double -> Shape
outline kind centre r turn =
  let corners offset radii =
        let n = Natural.toDouble (Natural.length radii)
         in MkPolygon (zipWith (corner offset n) [0 ..] radii)
      corner offset n i radius =
        let a = turn + offset + 2 * pi * i / n - pi / 2
            (x, y) = centre
         in (x + radius * cos a, y + radius * sin a)
      star points = corners 0 (take (2 * points) (cycle [r, r * 0.45]))
   in case kind of
        0 -> MkCircle centre r
        1 -> corners (pi / 4) (replicate 4 (r * 1.2))
        2 -> corners 0 (replicate 4 r)
        3 -> corners 0 (replicate 3 r)
        4 -> corners 0 (replicate 5 r)
        5 -> corners 0 (replicate 6 r)
        6 -> star 5
        _ -> star 8
