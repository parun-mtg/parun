{-# LANGUAGE Safe #-}

-- Numbers as Oracle text writes them (CR 107).
module Parun.Oracle.Syntax.Number where

import qualified Data.Text as Text
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Quantity as Quantity

-- | A number in digits or X: "3" damage, "X" life.
amount :: Grammar.Grammar s Quantity.Quantity
amount = Grammar.choice [literal Grammar.digits, x]

-- | X (CR 107.3).
x :: Grammar.Grammar s Quantity.Quantity
x = Grammar.exactly "X" (Quantity.InSlot Target.xSlot)

literal :: Grammar.Grammar s Integer -> Grammar.Grammar s Quantity.Quantity
literal = Grammar.embed Quantity.Literal (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing)

-- | A number of things past one spelled out: "two", "three".
several :: Grammar.Grammar s Integer
several = Grammar.spelled (fmap (\n -> (Prose.cardinal n, n)) [2 .. 20])

-- | So many of a noun, given in both numbers: "a card", "two cards", "X cards".
counted :: String -> String -> Grammar.Grammar s Quantity.Quantity
counted one many =
  Grammar.choice
    [ Grammar.exactly (Text.unpack (Prose.article (Text.pack one)) <> " " <> one) (Quantity.Literal 1),
      Grammar.after (Grammar.choice [literal several, x]) (" " <> many)
    ]

-- | A change to power and toughness (CR 208): "+2/+0", "-1/-1", "+X/+X". A zero
-- takes the other half's sign.
change :: Grammar.Grammar s (Quantity.Quantity, Quantity.Quantity)
change =
  let up = Grammar.before "+" amount
      down =
        Grammar.before
          "-"
          ( Grammar.choice
              [ Grammar.partial
                  (\n -> if n > 0 then Just (Quantity.Literal (negate n)) else Nothing)
                  (\q -> case q of Quantity.Literal n | n < 0 -> Just (negate n); _ -> Nothing)
                  Grammar.digits,
                Grammar.embed (Quantity.Arithmetic . Arithmetic.Negate) (\q -> case q of Quantity.Arithmetic (Arithmetic.Negate n) -> Just n; _ -> Nothing) x
              ]
          )
      minusZero = Grammar.exactly "-0" (Quantity.Literal 0)
      halves = Grammar.both
      over = Grammar.before "/"
   in Grammar.choice
        [ halves down (over minusZero),
          halves minusZero (over down),
          halves up (over up),
          halves up (over down),
          halves down (over up),
          halves down (over down)
        ]
