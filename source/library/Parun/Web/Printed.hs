{-# LANGUAGE Safe #-}

-- | The printed texts (Parun.PrintedTexts) as a sheet reads them: fetched
-- only once a player asks for one, so a sheet may be open before they come.
module Parun.Web.Printed where

import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.PrintedTexts as PrintedTexts
import qualified Parun.Types.PrintedTexts as PrintedTexts.Type
import qualified Parun.Types.PrintingIdentity as PrintingIdentity

-- | What the page has of the texts.
data Texts
  = -- | Not asked for yet, or on their way.
    MkComing
  | -- | They didn't load.
    MkFailed
  | MkHeld PrintedTexts.Type.PrintedTexts
  deriving (Eq, Show)

-- | What each of this many faces of the printing says, a line each, or why
-- it says nothing: never the Oracle text in its place. No faces before they
-- come, or where no face's is recorded.
linesOf :: Texts -> PrintingIdentity.PrintingIdentity -> Int -> [[Text.Text]]
linesOf texts identity count =
  let line :: String -> [Text.Text]
      line = pure . Text.pack
   in case texts of
        MkComing -> []
        MkFailed -> List.replicate count (line "The printed text didn't load. Choose Printed again to retry.")
        MkHeld held | Foldable.all Maybe.isNothing (PrintedTexts.facesOf identity held) -> []
        MkHeld held -> take count (fmap (maybe (line "No printed text is recorded for this printing.") Text.lines) (PrintedTexts.facesOf identity held <> List.repeat Nothing))
