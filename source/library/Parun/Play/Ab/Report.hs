{-# LANGUAGE Safe #-}

-- | What `parun ab` says of an experiment.
module Parun.Play.Ab.Report where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Numeric
import qualified Numeric.Natural as Natural.Type
import qualified Parun.Extra.Natural as Natural
import qualified Parun.Play.Ab.Score as Score
import qualified Parun.Play.Command as Command
import qualified Parun.Play.Match as Match
import qualified Parun.Play.Meta as Meta
import qualified Parun.Types.AbCount as AbCount
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbPairing as AbPairing
import qualified Parun.Types.AbVerdict as AbVerdict
import qualified Parun.Types.SequentialTest as SequentialTest

-- | The experiment's verdict, batches and deals, then each pairing's deals.
report :: SequentialTest.SequentialTest -> Text.Text -> (AbVerdict.AbVerdict, Natural.Type.Natural, [AbDeal.AbDeal]) -> [Text.Text]
report test name (verdict, batches, deals) =
  let counted = Score.count deals
      games = playedOut deals
      drawn = Natural.length (filter (\(_, winner, _) -> Maybe.isNothing winner) games)
      onPlay = Natural.length (filter (\(first, winner, _) -> winner == Just first) games)
      pairings = Map.fromListWith (flip (<>)) (fmap (\deal -> (AbDeal.pairing deal, [deal])) deals)
   in [ name <> Text.pack (": " <> said verdict <> "."),
        Text.pack ("Batches: " <> show batches <> ". Games: " <> show (2 * Natural.length deals) <> ", " <> show drawn <> " drawn, " <> show (2 * Natural.length deals - Natural.length games) <> " failed."),
        Text.pack "Deals: " <> tallies counted <> Text.pack ".",
        Text.pack "Of the deals that count, the change won " <> share (AbCount.won counted) (AbCount.won counted + AbCount.lost counted) <> Text.pack (". Sign test p " <> decimals 3 (fromRational (Score.signTest counted)) <> "."),
        Text.pack ("Log likelihood ratio " <> decimals 2 (Score.evidence test counted) <> ", stopping at " <> decimals 2 (fst (Score.bounds test)) <> " or " <> decimals 2 (snd (Score.bounds test)) <> "."),
        Text.pack "The change's game win rate: " <> maybe (Text.pack "none") (\r -> Meta.tenths False r <> Text.pack "%") (winRate counted) <> Text.pack ".",
        Text.pack "The seat on the play won " <> share onPlay (Natural.length games) <> Text.pack " of games.",
        Text.pack ("Median turns: " <> maybe "none" (decimals 1) (median (fmap (\(_, _, turn) -> turn) games)) <> "."),
        Text.pack "By pairing:"
      ]
        <> fmap (\(pairing, these) -> Text.pack ("  " <> AbPairing.one pairing <> " against " <> AbPairing.two pairing <> ": ") <> tallies (Score.count these) <> Text.pack ".") (Map.toList pairings)

said :: AbVerdict.AbVerdict -> String
said verdict = case verdict of
  AbVerdict.Better -> "better"
  AbVerdict.NotBetter -> "not better"
  AbVerdict.Undecided -> "undecided"

-- | Every kind of deal, the split and failed ones too, so a pairing the deal
-- decides shows.
tallies :: AbCount.AbCount -> Text.Text
tallies counted = Text.pack (show (AbCount.won counted) <> " won both ways, " <> show (AbCount.lost counted) <> " lost both ways, " <> show (AbCount.split counted) <> " split, " <> show (AbCount.failed counted) <> " left out for a failed game")

-- | Each game that reached a result: the seat that played first, the winner if
-- any, and the turn it ended on.
playedOut :: [AbDeal.AbDeal] -> [(Natural.Type.Natural, Maybe Natural.Type.Natural, Natural.Type.Natural)]
playedOut deals = do
  deal <- deals
  ending <- [AbDeal.inOne deal, AbDeal.inTwo deal]
  let first = Match.firstAt (AbDeal.number deal)
  case ending of
    AbEnding.Won winner turn -> [(first, Just (if winner == Command.idOf 1 then 1 else 2), turn)]
    AbEnding.Drawn turn -> [(first, Nothing, turn)]
    AbEnding.Failed _ -> []

-- | The change's share of its games over the deals finished both times, a split
-- deal half; Nothing with none.
winRate :: AbCount.AbCount -> Maybe Rational
winRate counted =
  let deals = AbCount.won counted + AbCount.lost counted + AbCount.split counted
   in if deals == 0 then Nothing else Just (1 / 2 + (toRational (AbCount.won counted) - toRational (AbCount.lost counted)) / (2 * toRational deals))

-- | Some of a number, with its percentage where there is one.
share :: Natural.Type.Natural -> Natural.Type.Natural -> Text.Text
share some total = Text.pack (show some <> " of " <> show total) <> if total == 0 then Text.empty else Text.pack " (" <> Meta.tenths False (toRational some / toRational total) <> Text.pack "%)"

-- | The middle number, or the mean of the middle two; Nothing of none.
median :: [Natural.Type.Natural] -> Maybe Double
median xs =
  let n = Foldable.length xs
      middle = take (if even n then 2 else 1) (drop (div (n - 1) 2) (List.sort xs))
   in if Foldable.null middle then Nothing else Just (Natural.toDouble (Foldable.sum middle) / Natural.toDouble (Natural.length middle))

decimals :: Int -> Double -> String
decimals n x = Numeric.showFFloat (Just n) x ""
