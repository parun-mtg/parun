{-# LANGUAGE Safe #-}

-- | What crosses between Haskell and the page's script: patches out as JSON,
-- stamped with the version of the view they bring the page to, and an
-- event's version and path in, the path as dotted child indices. Pure, so tested natively; the
-- page's half is @source/web/page.js@.
module Parun.Web.Wire where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import Data.Sequence ((|>))
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Builder as Builder
import qualified Parun.Extra.Int as Int
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Json.Value as Value
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Patch as Patch
import qualified Text.Read as Read

-- | The patches, in order, bringing the page to the view of this version.
patches :: Natural.Natural -> Seq.Seq (Patch.Patch msg) -> String
patches n ps =
  Builder.toString . Value.encode $
    Value.object
      [ Value.pair "version" . Value.integer $ toInteger n,
        Value.pair "patches" . Value.array . fmap patch $ Foldable.toList ps
      ]

-- | The version of the view that these patches bring the page to from the
-- one of this version, if any: the first is 1, and a view the patches change
-- is the next. A view they leave as it was keeps its version.
nextVersion :: Maybe Natural.Natural -> Seq.Seq (Patch.Patch msg) -> Natural.Natural
nextVersion before ps = case before of
  Nothing -> 1
  Just n
    | Seq.null ps -> n
    | otherwise -> n + 1

patch :: Patch.Patch msg -> Value.Value
patch p =
  let op name at rest = Value.object $ Value.pair "op" (Value.string name) : Value.pair "path" (path at) : rest
   in case p of
        Patch.MkReplace at node -> op "replace" at [Value.pair "node" $ html node]
        Patch.MkSetProperty at name value -> op "set" at [Value.pair "name" $ Value.text name, Value.pair "value" $ Value.text value]
        Patch.MkRemoveProperty at name -> op "remove" at [Value.pair "name" $ Value.text name]
        Patch.MkAppend at nodes -> op "append" at [Value.pair "nodes" . Value.array . fmap html $ Foldable.toList nodes]
        Patch.MkTruncate at count -> op "truncate" at [Value.pair "count" . Value.integer $ toInteger count]
        Patch.MkArrange at sources -> op "arrange" at [Value.pair "sources" . Value.array . fmap source $ Foldable.toList sources]

path :: Seq.Seq Natural.Natural -> Value.Value
path = Value.array . fmap (Value.integer . toInteger) . Foldable.toList

source :: Patch.Source msg -> Value.Value
source s = case s of
  Patch.MkKept index -> Value.object [Value.pair "kept" . Value.integer $ toInteger index]
  Patch.MkCreated node -> Value.object [Value.pair "node" $ html node]

-- | A node as the page builds it; handlers stay in Haskell, and keys only
-- steer the diff.
html :: Html.Html msg -> Value.Value
html node =
  let property attribute = case attribute of
        Attribute.MkProperty name value -> [Value.array [Value.text name, Value.text value]]
        Attribute.MkOn _ _ -> []
   in case node of
        Html.MkText t -> Value.object [Value.pair "text" $ Value.text t]
        Html.MkElement element ->
          Value.object
            [ Value.pair "tag" . Value.text $ Html.tag element,
              Value.pair "props" . Value.array . foldMap property $ Html.attributes element,
              Value.pair "children" . Value.array . fmap html . Foldable.toList . Html.childList $ Html.children element
            ]

-- | A view the page showed: its version, and the patches that brought the
-- page to it from the one before.
data Shown msg = MkShown
  { version :: Natural.Natural,
    view :: Html.Html msg,
    brought :: Seq.Seq (Patch.Patch msg)
  }

-- | How many views back an event made on one still resolves (eventAt).
kept :: Int
kept = 16

-- | The views shown, oldest first, once this one is: an unchanged view
-- (nextVersion) takes the place of the one of its version, and only the
-- last 'kept' stay.
remember :: Shown msg -> Seq.Seq (Shown msg) -> Seq.Seq (Shown msg)
remember s history = case Seq.viewr history of
  rest Seq.:> latest | version latest == version s -> rest |> latest {view = view s}
  _ -> Seq.drop (Seq.length history + 1 - kept) (history |> s)

-- | What the event of this name, made at this path on the view of the
-- version given, takes in the last view shown. One made on an older view
-- takes what the element there now takes, provided the patches since kept
-- that element (follow) and it takes the same there as it did; one whose
-- view is no longer kept, or whose element is gone, takes nothing. The empty
-- version, from the page's own chrome rather than the view, takes what
-- the last view takes.
eventAt :: (Eq msg) => Text.Text -> Text.Text -> Text.Text -> Seq.Seq (Shown msg) -> Maybe msg
eventAt event made t history = do
  current <- case Seq.viewr history of
    _ Seq.:> latest -> Just latest
    Seq.EmptyR -> Nothing
  at <- eventPath t
  if Text.null made
    then Html.handler event at (view current)
    else do
      v <- natural made
      i <- Seq.findIndexL ((== v) . version) history
      original <- Seq.lookup i history
      now <- follow (foldMap brought (Seq.drop (i + 1) history)) at
      msg <- Html.handler event now (view current)
      Monad.guard (Html.handler event at (view original) == Just msg)
      Just msg

-- | Where the node at this path is after these patches, Nothing where they
-- replace or remove it or an element it is in.
follow :: Seq.Seq (Patch.Patch msg) -> Seq.Seq Natural.Natural -> Maybe (Seq.Seq Natural.Natural)
follow ps start =
  let step at p = case p of
        Patch.MkReplace q _ -> if within q at then Nothing else Just at
        Patch.MkSetProperty {} -> Just at
        Patch.MkRemoveProperty {} -> Just at
        Patch.MkAppend {} -> Just at
        Patch.MkTruncate q count -> case child q at of
          Just i | i >= count -> Nothing
          _ -> Just at
        Patch.MkArrange q sources -> case child q at of
          Just i -> do
            j <- Seq.findIndexL (\s -> case s of Patch.MkKept k -> k == i; Patch.MkCreated _ -> False) sources
            Just (Seq.update (Seq.length q) (Int.toNaturalSaturating j) at)
          Nothing -> Just at
      within q at = Seq.take (Seq.length q) at == q
      child q at = if Seq.length at > Seq.length q && within q at then Seq.lookup (Seq.length q) at else Nothing
   in Foldable.foldlM step start ps

-- | An event's path as the page sends it: child indices joined by dots, the
-- empty text for the root. Nothing for anything else.
eventPath :: Text.Text -> Maybe (Seq.Seq Natural.Natural)
eventPath t
  | Text.null t = Just Seq.empty
  | otherwise = fmap Seq.fromList . traverse natural $ Text.Extra.splitOn (pure '.') t

-- | Decimal digits, Nothing for anything else: Natural's Read throws on a
-- minus sign rather than failing.
natural :: Text.Text -> Maybe Natural.Natural
natural i = if not (Text.null i) && Text.all Char.isDigit i then Read.readMaybe $ Text.unpack i else Nothing
