{-# LANGUAGE Safe #-}

module Parun.Web.IconSpec where

import qualified Control.Monad as Monad
import qualified Data.ByteString as ByteString
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified GHC.Stack as Stack
import qualified Parun.Extra.Encoding as Encoding.Extra
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Spec as Spec
import qualified Parun.Web.Icon as Icon

spec :: (Stack.HasCallStack) => Spec.Spec IO n -> n ()
spec s = Spec.describe s "Parun.Web.Icon"
  . Spec.it s "the sprite in index.html draws exactly the icons"
  $ do
    page <- ByteString.readFile "source/web/index.html" >>= either (fail . Text.unpack) pure . Encoding.Extra.decodeUtf8
    let drawn :: Set.Set Text.Text
        drawn =
          Set.fromList
            ( do
                rest <- drop 1 (Text.Extra.splitOn ('<' :| "symbol id=\"") page)
                let name = Text.takeWhile (/= '"') rest
                Monad.guard (Text.isPrefixOf (Text.pack "ui-") name)
                pure name
            )
    Spec.assertEq s drawn (Set.fromList (fmap Icon.iconId [minBound .. maxBound]))
