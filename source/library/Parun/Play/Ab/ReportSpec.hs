{-# LANGUAGE Safe #-}

module Parun.Play.Ab.ReportSpec where

import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Play.Ab.Report as Report
import qualified Parun.Play.Command as Command
import qualified Parun.Spec as Spec
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbPairing as AbPairing
import qualified Parun.Types.AbVerdict as AbVerdict
import qualified Parun.Types.SequentialTest as SequentialTest

spec :: (Stack.HasCallStack, Applicative m, Monad n) => Spec.Spec m n -> n ()
spec s = Spec.describe s "Parun.Play.Ab.Report" $ do
  let seat n = AbEnding.Won (Command.idOf n)
      broken = AbEnding.Failed (Text.pack "end of input")
      deal pairing number one two = AbDeal.MkAbDeal {AbDeal.pairing = pairing, AbDeal.number = number, AbDeal.inOne = one, AbDeal.inTwo = two}
      strong = AbPairing.MkAbPairing {AbPairing.one = "a.txt", AbPairing.two = "b.txt"}
      weak = AbPairing.MkAbPairing {AbPairing.one = "c.txt", AbPairing.two = "c.txt"}
      report = Report.report SequentialTest.standard (Text.pack "finals")

  Spec.it s "reports the verdict, every kind of deal, and each pairing's" $
    Spec.assertEq
      s
      ( report
          ( AbVerdict.Undecided,
            2,
            [ deal strong 0 (seat 1 9) (seat 2 11),
              deal strong 1 (seat 1 10) (seat 2 12),
              deal strong 2 (seat 2 14) (seat 1 13),
              deal weak 0 (seat 1 8) (seat 1 8),
              deal weak 1 (AbEnding.Drawn 60) (seat 1 20),
              deal weak 2 (seat 1 9) broken
            ]
          )
      )
      ( fmap
          Text.pack
          [ "finals: undecided.",
            "Batches: 2. Games: 12, 1 drawn, 1 failed.",
            "Deals: 2 won both ways, 1 lost both ways, 2 split, 1 left out for a failed game.",
            "Of the deals that count, the change won 2 of 3 (66.7%). Sign test p 1.000.",
            "Log likelihood ratio 0.16, stopping at -2.94 or 2.94.",
            "The change's game win rate: 60.0%.",
            "The seat on the play won 6 of 11 (54.5%) of games.",
            "Median turns: 11.0.",
            "By pairing:",
            "  a.txt against b.txt: 2 won both ways, 1 lost both ways, 0 split, 0 left out for a failed game.",
            "  c.txt against c.txt: 0 won both ways, 0 lost both ways, 2 split, 1 left out for a failed game."
          ]
      )

  Spec.it s "reports no rate where every game failed" $
    Spec.assertEq
      s
      (take 8 (report (AbVerdict.Undecided, 1, [deal weak 0 broken broken])))
      ( fmap
          Text.pack
          [ "finals: undecided.",
            "Batches: 1. Games: 2, 0 drawn, 2 failed.",
            "Deals: 0 won both ways, 0 lost both ways, 0 split, 1 left out for a failed game.",
            "Of the deals that count, the change won 0 of 0. Sign test p 1.000.",
            "Log likelihood ratio 0.00, stopping at -2.94 or 2.94.",
            "The change's game win rate: none.",
            "The seat on the play won 0 of 0 of games.",
            "Median turns: none."
          ]
      )

  Spec.it s "the median of an even number is the mean of its middle two" $
    Spec.assertEq s (fmap Report.median [[], [7], [9, 7], [30, 7, 9]]) [Nothing, Just 7, Just 8, Just 9]
