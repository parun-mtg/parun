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
import qualified Parun.Types.Plus as Plus
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Times as Times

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
            pure (q, Scope.heeding q after, rest),
          Grammar.render = \s q -> Monad.guard (Scope.much s == Just q) *> fmap (fmap (Scope.heeding q)) (Grammar.render named s ())
        }

-- | 'amount', or "that much".
measured :: Grammar Quantity.Quantity
measured = Grammar.choice [thatMuch "that much", amount, reckoned]

-- | A number worked out from X or an event's: "twice X", "X plus 2".
reckoned :: Grammar Quantity.Quantity
reckoned =
  let plus = Grammar.embed (\(n, k) -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n (Quantity.Literal k)))) (\q -> case q of Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n (Quantity.Literal k))) -> Just (n, k); _ -> Nothing)
   in Grammar.choice [doubled (Grammar.choice [thatMuch "that much", unsaid]), plus (Grammar.both x (Grammar.before " plus " (Grammar.admitting (const (> 0)) Grammar.digits)))]

-- | A number and one more or less: "that many cards plus one", "X minus one".
stepped :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
stepped g =
  let by (end, k) =
        Grammar.embed
          (\n -> Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n (Quantity.Literal k))))
          (\q -> case q of Quantity.Arithmetic (Arithmetic.Plus (Plus.MkPlus n _)) -> Just n; _ -> Nothing)
          (Grammar.after g end)
   in Grammar.choice (fmap by [(" plus one", 1), (" minus one", -1)])

-- | X, but written only where no words say what it is: "twice the number of cards
-- in your hand" is not "twice X, where X is" that.
unsaid :: Grammar Quantity.Quantity
unsaid =
  x
    { Grammar.render = \s q -> case q of
        Quantity.InSlot _ -> Grammar.render x s q
        _ -> []
    }

-- | Twice a number (CR 107.1).
doubled :: Grammar Quantity.Quantity -> Grammar Quantity.Quantity
doubled = Grammar.embed (Quantity.Arithmetic . Arithmetic.Times . Times.MkTimes (Quantity.Literal 2)) (\q -> case q of Quantity.Arithmetic (Arithmetic.Times (Times.MkTimes _ n)) -> Just n; _ -> Nothing) . Grammar.before "twice "

literal :: Grammar.Grammar s Integer -> Grammar.Grammar s Quantity.Quantity
literal = Grammar.embed Quantity.Literal (\q -> case q of Quantity.Literal n -> Just n; _ -> Nothing)

-- | A number of things past one spelled out: "two", "three".
several :: Grammar.Grammar s Integer
several = Grammar.spelled ((Text.pack "one hundred", 100) : (Text.pack "100", 100) : (Text.pack "200", 200) : (Text.pack "thirty", 30) : (Text.pack "fifty", 50) : fmap (\n -> (Prose.cardinal n, n)) [2 .. 20])

-- | How often something is done over: "twice", "three times".
times :: Grammar.Grammar s Integer
times = Grammar.spelled ((Text.pack "twice", 2) : fmap (\n -> (Prose.cardinal n <> Text.pack " times", n)) [3 .. 5])

-- | So many of a noun, given in both numbers: "a card", "two cards", "X cards".
counted :: String -> String -> Grammar Quantity.Quantity
counted one many =
  Grammar.choice
    [ Grammar.exactly (Text.unpack (Prose.article (Text.pack one)) <> " " <> one) (Quantity.Literal 1),
      Grammar.after manifold (" " <> many)
    ]

-- | How many of a noun in the plural: "two", "X", "that many".
manifold :: Grammar Quantity.Quantity
manifold = Grammar.choice [thatMuch "that many", literal several, x, doubled (Grammar.choice [thatMuch "that many", unsaid])]

-- | So many of a symbol: "{E}{E}", "eight {E}".
symbols :: String -> Grammar.Grammar s Integer
symbols one = Grammar.spelled (fmap (\n -> (Prose.symbols (Text.pack one) n, n)) ([1 .. 20] <> [50]))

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
