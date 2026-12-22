{-# LANGUAGE Safe #-}
{-# OPTIONS_GHC -O0 #-}

-- Covers Parun.Oracle.Syntax against the pool: what it reads in each card's
-- stamped text is what the card's data, written by hand and tested by play,
-- says. A disagreement is a wrong reading or a wrong card.
module Parun.OracleReadingSpec where

import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Map.Strict as Map
import qualified Data.Maybe as Maybe
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Data.Text.IO as Text.IO
import qualified Data.Traversable as Traversable
import qualified GHC.Stack as Stack
import qualified Parun.Codec.ActivatedAbility as Codec.ActivatedAbility
import qualified Parun.Codec.Card as Codec.Card
import qualified Parun.Codec.GrantedAbility as Codec.GrantedAbility
import qualified Parun.Codec.Modal as Codec.Modal
import qualified Parun.Codec.TargetSlot as Codec.TargetSlot
import qualified Parun.Codec.TriggeredAbility as Codec.TriggeredAbility
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.Oracle as Oracle
import qualified Parun.Oracle.Syntax.Ability as Ability
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Registry as Registry
import qualified Parun.Slug as Slug
import qualified Parun.Spec as Spec
import qualified Parun.Trustworthy.Directory as Directory
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Card as Card
import qualified Parun.Types.DataRoot as DataRoot
import qualified Parun.Types.Face as Face
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.TriggeredAbility as TriggeredAbility

spec :: (Stack.HasCallStack, Monad n) => Spec.Spec IO n -> DataRoot.DataRoot -> [(FilePath, Either Text.Text Card.Card)] -> n ()
spec s dataRoot corpus = Spec.describe s "Parun.Oracle.Syntax" $ do
  let cards = Maybe.mapMaybe Registry.referenceCard corpus
      slug = Text.unpack . Slug.unwrap . Registry.filedAs
      -- Both cases read this, so it is read once.
      faces = do
        card <- cards
        face <- Foldable.toList (Card.faces card)
        pure (slug card, face, filter (not . Foldable.null . snd) (fmap (\passage -> (passage, Ability.parse (Oracle.scopeOf face) [] passage)) (Oracle.passages face)))
      findings = fmap (\(name, face, passages) -> (name, misread face passages)) faces
      misreadings = Map.fromListWith (flip (<>)) (filter (not . Foldable.null . snd) findings)
      directory = Registry.rootIn dataRoot <> "/../oracle-misread"

  -- Each exception is a file of its own, data/oracle-misread/SLUG.txt, holding
  -- the reason, so that parallel branches cannot conflict.
  Spec.it s "what the text of each card says is what the card does, but for those listed" $ do
    files <- Directory.listDirectory directory
    listed <- fmap Map.fromList . Traversable.for files $ \file -> do
      reason <- Text.IO.readFile (directory <> "/" <> file)
      pure (Maybe.maybe file Text.unpack (Text.stripSuffix (Text.pack ".txt") (Text.pack file)), Text.strip reason)
    Spec.assertEqWith s "misread, but unlisted" (Map.toList (Map.difference misreadings listed)) []
    Spec.assertEqWith s "listed, but read rightly or no pool card" (Map.keys (Map.difference listed misreadings)) []
    Spec.assertEqWith s "listed with no reason" (Map.keys (Map.filter Text.null listed)) []

  -- parse (render (parse text)) = parse text. Weaker than the case above, which
  -- it covers what that one cannot: what no card's data says.
  Spec.it s "each text read is worded so as to be read the same again" $ do
    let unstable = do
          (name, face, passages) <- faces
          (passage, reading : _) <- passages
          let wordings = fmap Text.toLower (Ability.render (Text.pack Reference.self) (Oracle.scopeOf face) reading)
          Monad.guard (Foldable.notElem (Just reading) (fmap (Maybe.listToMaybe . Ability.parse (Oracle.scopeOf face) []) wordings))
          pure (name, passage)
    Spec.assertEq s unstable []

-- | The passages of a face, each with its readings, read as nothing the face
-- has.
misread :: Face.Face Card.Card -> [(Text.Text, [Ability.Ability])] -> [Text.Text]
misread face passages =
  let abilities = held face
      -- Reading a passage with an ability's own slot names, in each order the
      -- text may announce them, makes the two comparable.
      namings = ListUtils.nubOrd (Foldable.concatMap (take 24 . List.permutations . slotNames) abilities)
      known = Set.fromList (fmap (written . said) abilities)
      holds :: [Ability.Ability] -> Bool
      holds = Foldable.any (\reading -> Set.member (written (said reading)) known)
      keyworded a = case a of
        Ability.Keywords ks -> Foldable.all (\k -> Map.member k (Face.keywords face)) ks
        _ -> False
      agrees (passage, readings) = Foldable.any keyworded readings || holds readings || Foldable.any (\names -> holds (Ability.parse (Oracle.scopeOf face) names passage)) namings
   in fmap fst (filter (not . agrees) passages)

-- | A face's abilities of the kinds 'Ability.parse' reads, but for keywords.
held :: Face.Face Card.Card -> [Ability.Ability]
held face =
  (Monad.guard (Face.spell face /= Face.defaultSpell) *> [Ability.Spell (Face.spell face)])
    <> fmap Ability.Enchant (Face.enchant face)
    <> fmap Ability.Activated (Face.activatedAbilities face)
    <> fmap Ability.Triggered (Face.triggeredAbilities face)

slotNames :: Ability.Ability -> [SlotName.SlotName]
slotNames a =
  let named = Foldable.concatMap (Map.keys . Mode.targetSlots) . Modal.modes
   in case a of
        Ability.Keywords _ -> []
        Ability.Enchant _ -> []
        Ability.Spell m -> named m
        Ability.Activated x -> named (ActivatedAbility.modal x)
        Ability.Triggered x -> named (TriggeredAbility.modal x)

written :: Value.Value -> String
written = show

-- | An ability as JSON, with what card data may write in more than one way
-- written in one.
said :: Ability.Ability -> Value.Value
said a =
  let granted = Codec.GrantedAbility.codec Codec.Card.codec
   in canonical $ case a of
        Ability.Keywords ks -> Value.string (show (List.sort ks))
        Ability.Enchant slot -> Codec.encode Codec.TargetSlot.codec slot
        Ability.Spell m -> Codec.encode (Codec.Modal.codec Codec.Card.codec granted) m
        Ability.Activated x -> Codec.encode (Codec.ActivatedAbility.codec Codec.Card.codec granted) x
        Ability.Triggered x -> Codec.encode (Codec.TriggeredAbility.codec Codec.Card.codec granted) x

-- | The equivalences 'said' applies, innermost first. Everything here goes
-- unchecked, so each is two ways to write one thing, never two things.
canonical :: Value.Value -> Value.Value
canonical value = case value of
  Value.Array (Array.MkArray vs) -> Value.array (Foldable.concatMap (copies . canonical) vs)
  Value.Object (Object.MkObject ps) -> settled (fmap (\(Pair.MkPair k v) -> (Text.unpack (String.unwrap k), canonical v)) ps)
  -- A slot's name for the value of X, which cards write in either case.
  Value.String t | Text.toLower (String.unwrap t) == Text.pack "x" -> Value.string "X"
  _ -> value

-- | "Add {G}{G}" as one mana twice, whatever the count beside it.
copies :: Value.Value -> [Value.Value]
copies v = case fields v of
  Just fs
    | lookup "type" fs == Just (Value.string "AddMana"),
      Just inner <- lookup "value" fs >>= fields,
      Just "OfType" <- lookup "production" inner >>= tagOf,
      Just count <- lookup "count" inner,
      n : _ <- filter (\k -> count == tagged "Literal" (Value.integer (toInteger k))) [2 .. 10] ->
        replicate n (tagged "AddMana" (object (filter ((/= "count") . fst) inner)))
  _ -> [v]

settled :: [(String, Value.Value)] -> Value.Value
settled ps =
  let source = tag "IsSource"
      emptyAnd = tagged "And" (Value.array [])
      hosted = tagged "HasAttached" source
      creature = tagged "HasCardType" (Value.string "Creature")
      -- What a default already says: an ability is about its source, and an
      -- empty conjunction asks nothing.
      kept = filter (\(k, v) -> v /= tag "Self" && v /= emptyAnd && not (graveyard k v)) ps
      -- A card targeted in a graveyard comes out of it.
      graveyard k v = k == "origin" && v == Value.string "Graveyard" && lookup "ref" ps /= Just (tagged "InSlot" (Value.string "self"))
      sortedOf = List.sortOn written
   in case (lookup "type" ps >>= textOf, lookup "value" ps) of
        (Just "And", Just (Value.Array (Array.MkArray vs))) ->
          let flat = ListUtils.nubOrdOn written (Foldable.concatMap (\v -> Maybe.fromMaybe [v] (members "And" v)) vs)
              -- A filter over permanents looks at the battlefield anyway (CR 109.2).
              asked = filter (/= tagged "IsInZone" (Value.string "Battlefield")) flat
              -- What an Equipment or an Aura on a creature is attached to.
              -- "~ or another": what else is asked is so of the source.
              (mixed, rest) = List.partition ((== Just True) . fmap (Foldable.elem source) . members "Or") asked
              over = if Foldable.elem hosted asked then hosted : List.delete creature (List.delete hosted asked) else asked
           in case (mixed, sortedOf over) of
                ([one], _) ->
                  let others = Foldable.concatMap (filter (/= source)) (members "Or" one)
                   in tagged "Or" (Value.array (sortedOf [source, settled [("type", Value.string "And"), ("value", Value.array (others <> rest))]]))
                (_, [v]) -> v
                (_, sorted) -> tagged "And" (Value.array sorted)
        (Just "Or", Just (Value.Array (Array.MkArray vs))) -> tagged "Or" (Value.array (sortedOf vs))
        (Just "IsHostOfSource", Nothing) -> hosted
        (Just "Relative", Just v) | v == Value.string "You" -> tagged "InSlot" (Value.string "you")
        (Just "EachMatching", Just v) | v == source -> tagged "InSlot" (Value.string "self")
        (Just "Matching", Just v) | v == source -> tag "Self"
        (Just "Players", Just v) | v == object [("players", tagged "InSlot" (Value.string "you"))] -> tagged "InSlot" (Value.string "you")
        (Just "RemoveCounters", Just v)
          | Just fs <- fields v,
            lookup "whichPermanent" fs == Just source,
            Just kind <- lookup "kind" fs >>= fields >>= lookup "value" ->
              tagged "RemoveCountersFromThis" (object (("kind", kind) : filter ((== "count") . fst) fs))
        -- Only its controller sacrifices a permanent (CR 701.21a).
        (Just "Sacrifice", Just v) | Just fs <- fields v -> tagged "Sacrifice" (object (fmap (fmap unheld) fs))
        _ -> object (if Foldable.elem "type" (fmap fst ps) then ps else fmap joined kept)

-- | A conjunction without "you control".
unheld :: Value.Value -> Value.Value
unheld v =
  let mine = tagged "HeldBy" (object [("holder", Value.string "Controller"), ("relation", Value.string "You")])
   in case members "And" v of
        Just vs -> settled [("type", Value.string "And"), ("value", Value.array (List.delete mine vs))]
        Nothing -> v

-- | Clauses holding nothing but effects as one clause, where no other clause
-- looks back at one by its place.
joined :: (String, Value.Value) -> (String, Value.Value)
joined (name, v) = case v of
  Value.Array (Array.MkArray vs)
    | name == "clauses",
      Just clauses <- traverse fields vs,
      Foldable.all ((== ["effects"]) . fmap fst) clauses ->
        (name, Value.array [object [("effects", Value.array (Foldable.concatMap (Foldable.concatMap (elements . snd)) clauses))]])
  _ -> (name, v)

elements :: Value.Value -> [Value.Value]
elements v = case v of
  Value.Array (Array.MkArray vs) -> vs
  _ -> []

-- | What an "And" or an "Or" holds.
members :: String -> Value.Value -> Maybe [Value.Value]
members name v = do
  fs <- fields v
  Monad.guard (lookup "type" fs == Just (Value.string name))
  fmap elements (lookup "value" fs)

fields :: Value.Value -> Maybe [(String, Value.Value)]
fields v = case v of
  Value.Object (Object.MkObject ps) -> Just (fmap (\(Pair.MkPair k x) -> (Text.unpack (String.unwrap k), x)) ps)
  _ -> Nothing

textOf :: Value.Value -> Maybe String
textOf v = case v of
  Value.String t -> Just (Text.unpack (String.unwrap t))
  _ -> Nothing

tagOf :: Value.Value -> Maybe String
tagOf v = fields v >>= lookup "type" >>= textOf

tag :: String -> Value.Value
tag t = object [("type", Value.string t)]

tagged :: String -> Value.Value -> Value.Value
tagged t v = object [("type", Value.string t), ("value", v)]

object :: [(String, Value.Value)] -> Value.Value
object = Value.object . fmap (uncurry Value.pair) . List.sortOn fst
