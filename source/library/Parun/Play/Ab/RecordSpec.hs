{-# LANGUAGE Safe #-}

module Parun.Play.Ab.RecordSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Ab.Record as Record
import qualified Parun.Play.Command as Command
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbPairing as AbPairing

spec :: (Stack.HasCallStack, Monad m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Ab.Record" $ do
  let one = AbPairing.MkAbPairing {AbPairing.one = "a deck.txt", AbPairing.two = "b.txt"}
      two = AbPairing.MkAbPairing {AbPairing.one = "c.txt", AbPairing.two = "c.txt"}
      deals =
        [ AbDeal.MkAbDeal {AbDeal.pairing = one, AbDeal.number = 0, AbDeal.inOne = AbEnding.Won (Command.idOf 1) 9, AbDeal.inTwo = AbEnding.Won (Command.idOf 2) 14},
          AbDeal.MkAbDeal {AbDeal.pairing = two, AbDeal.number = 1, AbDeal.inOne = AbEnding.Drawn 50, AbDeal.inTwo = AbEnding.Failed (Text.pack "end of input")}
        ]
      expected = fmap (\d -> (AbDeal.pairing d, AbDeal.number d)) deals
      settings = Text.pack "settings"
      written = Record.render settings deals

  Spec.it s "reads back each ending it writes" $
    Spec.assertEq s (Record.parse settings expected written) (Right deals)
  Spec.it s "keeps a failure's reason to one line of one column" $
    Spec.assertEq s (Record.ending (AbEnding.Failed (Text.pack "a\tb\n  c"))) (Text.pack "failed a b c")
  Spec.it s "refuses a batch played under other settings" $
    Spec.assertEq s (Record.parse (Text.pack "others") expected written) (Left (Text.pack "played under other settings"))
  Spec.it s "refuses other deals, a missing one, and an ending it can't read" $ do
    let other = Left (Text.pack "not this batch's deals")
    Spec.assertEqWith s "others" (Record.parse settings [(one, 0), (one, 1)] written) other
    Spec.assertEqWith s "a missing one" (Record.parse settings expected (Text.unlines (take 3 (Text.lines written)))) other
    Spec.assertEqWith s "an ending" (Record.parse settings (take 1 expected) (Text.unlines [settings, Record.header, Text.pack "a deck.txt\tb.txt\t0\twon 1 9\twon 3 14"])) other
