{-# LANGUAGE Safe #-}

-- | What crosses between Haskell and the page's script: patches out as JSON,
-- stamped with the version of the view they bring the page to, and an
-- event's version and path in, the path as dotted child indices. Pure, so tested natively; the
-- page's half is @source/web/page.js@.
module Parun.Web.Wire where

import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import qualified Data.Sequence as Seq
import qualified Data.Text as Text
import qualified Numeric.Natural as Natural
import qualified Parun.Extra.Builder as Builder
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Json.Value as Value
import qualified Parun.Web.Attribute as Attribute
import qualified Parun.Web.Html as Html
import qualified Parun.Web.Patch as Patch
import qualified Text.Read as Read

-- | The patches, in order, bringing the page to the view of this version.
patches :: Natural.Natural -> Seq.Seq (Patch.Patch msg) -> String
patches version ps =
  Builder.toString . Value.encode $
    Value.object
      [ Value.pair "version" . Value.integer $ toInteger version,
        Value.pair "patches" . Value.array . fmap patch $ Foldable.toList ps
      ]

-- | The version of the view that these patches bring the page to from the
-- one of this version, if any: the first is 1, and a view the patches change
-- is the next. A view they leave as it was keeps its version, so an event
-- made on it meanwhile still resolves (eventAt).
nextVersion :: Maybe Natural.Natural -> Seq.Seq (Patch.Patch msg) -> Natural.Natural
nextVersion before ps = case before of
  Nothing -> 1
  Just version
    | Seq.null ps -> version
    | otherwise -> version + 1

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

-- | The path of an event made on the view of the version given, into the
-- view of version `current`: Nothing where the two differ, since the path
-- may name another element there. The empty version, from the page's own
-- chrome rather than the view, takes any.
eventAt :: Natural.Natural -> Text.Text -> Text.Text -> Maybe (Seq.Seq Natural.Natural)
eventAt current version t
  | Text.null version || natural version == Just current = eventPath t
  | otherwise = Nothing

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
