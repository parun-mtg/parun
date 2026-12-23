{-# LANGUAGE Safe #-}

-- | A finished batch of `parun ab` as a file: the settings it was played
-- under, a header, and a line a deal.
module Parun.Play.Ab.Record where

import qualified Control.Monad as Monad
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Play.Command as Command
import qualified Parun.Types.AbDeal as AbDeal
import qualified Parun.Types.AbEnding as AbEnding
import qualified Parun.Types.AbPairing as AbPairing
import qualified Text.Read as Read

header :: Text.Text
header = Text.pack "seat 1\tseat 2\tdeal\tchange in seat 1\tchange in seat 2"

render :: Text.Text -> [AbDeal.AbDeal] -> Text.Text
render settings deals = Text.unlines (settings : header : fmap row deals)

row :: AbDeal.AbDeal -> Text.Text
row deal =
  Text.intercalate
    (Text.pack "\t")
    [ Text.pack (AbPairing.one (AbDeal.pairing deal)),
      Text.pack (AbPairing.two (AbDeal.pairing deal)),
      Text.pack (show (AbDeal.number deal)),
      ending (AbDeal.inOne deal),
      ending (AbDeal.inTwo deal)
    ]

-- | An ending as 'endingOf' reads it, a failure's reason on one line.
ending :: AbEnding.AbEnding -> Text.Text
ending e = case e of
  AbEnding.Won winner turn -> Text.pack ("won " <> (if winner == Command.idOf 1 then "1" else "2") <> " " <> show turn)
  AbEnding.Drawn turn -> Text.pack ("drawn " <> show turn)
  AbEnding.Failed reason -> Text.unwords (Text.pack "failed" : Text.words reason)

endingOf :: Text.Text -> Maybe AbEnding.AbEnding
endingOf text = case Text.unpack <$> Text.words text of
  ["won", seat, turn] -> AbEnding.Won . Command.idOf <$> Monad.mfilter (\n -> n == 1 || n == 2) (Read.readMaybe seat) <*> Read.readMaybe turn
  ["drawn", turn] -> AbEnding.Drawn <$> Read.readMaybe turn
  "failed" : reason -> Just (AbEnding.Failed (Text.pack (unwords reason)))
  _ -> Nothing

-- | The deals of a batch's file, which must have been played under these
-- settings and be exactly these pairings' deals; or why they can't be used.
parse :: Text.Text -> [(AbPairing.AbPairing, Natural.Natural)] -> Text.Text -> Either Text.Text [AbDeal.AbDeal]
parse settings expected contents = case Text.lines contents of
  first : second : rest
    | first /= settings -> Left (Text.pack "played under other settings")
    | second == header,
      Just deals <- traverse dealOf rest,
      fmap (\deal -> (AbDeal.pairing deal, AbDeal.number deal)) deals == expected ->
        Right deals
  _ -> Left (Text.pack "not this batch's deals")

dealOf :: Text.Text -> Maybe AbDeal.AbDeal
dealOf line = case Text.splitOn (Text.pack "\t") line of
  [one, two, number, inOne, inTwo] -> do
    n <- Read.readMaybe (Text.unpack number)
    first <- endingOf inOne
    second <- endingOf inTwo
    pure AbDeal.MkAbDeal {AbDeal.pairing = AbPairing.MkAbPairing {AbPairing.one = Text.unpack one, AbPairing.two = Text.unpack two}, AbDeal.number = n, AbDeal.inOne = first, AbDeal.inTwo = second}
  _ -> Nothing
