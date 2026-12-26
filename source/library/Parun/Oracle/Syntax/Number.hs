{-# LANGUAGE Safe #-}

-- Numbers as Oracle text writes them (CR 107).
module Parun.Oracle.Syntax.Number where

import qualified Control.Monad as Monad
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Oracle.Prose as Prose
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.Arithmetic as Arithmetic
import qualified Parun.Types.Quantity as Quantity

type Grammar = Grammar.Grammar Scope.Scope

-- | A number in digits or X: "3" damage, "X" life.
amount :: Grammar Quantity.Quantity
amount = Grammar.choice [literal Grammar.digits, x]

-- | X (CR 107.3): the one announced, or what the sentence says it is.
x :: Grammar Quantity.Quantity
x =
  let named = Grammar.word "X"
      announced s = Maybe.fromMaybe (Quantity.InSlot Target.xSlot) (Scope.variable s)
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens named,
          Grammar.parse = \s t -> do
            ((), after, rest) <- Grammar.parse named s t
            Monad.guard (Maybe.isJust (Scope.defined s) || not (Scope.spent s))
            pure (Maybe.fromMaybe (announced s) (Scope.defined s), after, rest),
          Grammar.render = \s q -> case q of
            Quantity.Literal _ -> []
            Quantity.Arithmetic (Arithmetic.Negate _) -> []
            _
              | q == announced s -> Monad.guard (Maybe.isNothing (Scope.defined s)) *> Grammar.render named s ()
              | otherwise -> Monad.guard (maybe True (== q) (Scope.defined s)) *> Grammar.render named s {Scope.defined = Just q} ()
        }

-- | "That much" or "that many": the amount of the event before it.
thatMuch :: String -> Grammar Quantity.Quantity
thatMuch words_ =
  let named = Grammar.word words_
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens named,
          Grammar.parse = \s t -> do
            q <- foldMap pure (Scope.much s)
            ((), after, rest) <- Grammar.parse named s t
            pure (q, after, rest),
          Grammar.render = \s q -> Monad.guard (Scope.much s == Just q) *> Grammar.render named s ()
        }

-- | 'amount', or "that much".
measured :: Grammar Quantity.Quantity
measured = Grammar.choice [thatMuch "that much", amount]

literal :: Grammar.Grammar s Integer -> Grammar.Grammar s Quantity.Quantity
literal = Grammar.embed Quantity.Literal (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing)

-- | A number of things past one spelled out: "two", "three".
several :: Grammar.Grammar s Integer
several = Grammar.spelled ((Text.pack "one hundred", 100) : fmap (\n -> (Prose.cardinal n, n)) [2 .. 20])

-- | So many of a noun, given in both numbers: "a card", "two cards", "X cards".
counted :: String -> String -> Grammar Quantity.Quantity
counted one many =
  Grammar.choice
    [ Grammar.exactly (Text.unpack (Prose.article (Text.pack one)) <> " " <> one) (Quantity.Literal 1),
      Grammar.after manifold (" " <> many)
    ]

-- | How many of a noun in the plural: "two", "X", "that many".
manifold :: Grammar Quantity.Quantity
manifold = Grammar.choice [thatMuch "that many", literal several, x]

-- | So many of a symbol: "{E}{E}", "eight {E}".
symbols :: String -> Grammar.Grammar s Integer
symbols one = Grammar.spelled (fmap (\n -> (Prose.symbols (Text.pack one) n, n)) [1 .. 20])

-- | A change to power and toughness (CR 208): "+2/+0", "-1/-1", "+X/+X". A zero
-- takes the other half's sign.
change :: Grammar (Quantity.Quantity, Quantity.Quantity)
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
