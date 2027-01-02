{-# LANGUAGE Safe #-}

-- What an ability read out of Oracle text ('Parun.Oracle.Syntax.Ability') comes
-- to, whichever of the ways card data has of writing it is used: two readings
-- alike here are one meaning.
module Parun.Ingest.Meaning where

import qualified Control.Applicative as Applicative
import qualified Control.Monad as Monad
import qualified Data.Containers.ListUtils as ListUtils
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.List.NonEmpty as NonEmpty
import qualified Data.Maybe as Maybe
import qualified Data.Text as Text
import qualified Parun.Codec.ActivatedAbility as Codec.ActivatedAbility
import qualified Parun.Codec.AlternativeCost as Codec.AlternativeCost
import qualified Parun.Codec.Card as Codec.Card
import qualified Parun.Codec.CastingPermission as Codec.CastingPermission
import qualified Parun.Codec.CastingRestriction as Codec.CastingRestriction
import qualified Parun.Codec.Cost as Codec.Cost
import qualified Parun.Codec.CostComponent as Codec.CostComponent
import qualified Parun.Codec.CostReduction as Codec.CostReduction
import qualified Parun.Codec.Counterability as Codec.Counterability
import qualified Parun.Codec.DeckLimit as Codec.DeckLimit
import qualified Parun.Codec.DeckRule as Codec.DeckRule
import qualified Parun.Codec.Effect as Codec.Effect
import qualified Parun.Codec.GrantedAbility as Codec.GrantedAbility
import qualified Parun.Codec.HandAction as Codec.HandAction
import qualified Parun.Codec.Keyword as Codec.Keyword
import qualified Parun.Codec.Modal as Codec.Modal
import qualified Parun.Codec.OptionalCost as Codec.OptionalCost
import qualified Parun.Codec.PlayerStaticAbility as Codec.PlayerStaticAbility
import qualified Parun.Codec.PrintedReplacement as Codec.PrintedReplacement
import qualified Parun.Codec.Quantity as Codec.Quantity
import qualified Parun.Codec.RuleAbilities as Codec.RuleAbilities
import qualified Parun.Codec.StaticAbility as Codec.StaticAbility
import qualified Parun.Codec.TargetSlot as Codec.TargetSlot
import qualified Parun.Codec.TriggeredAbility as Codec.TriggeredAbility
import qualified Parun.Json.Array as Array
import qualified Parun.Json.Object as Object
import qualified Parun.Json.Pair as Pair
import qualified Parun.Json.String as String
import qualified Parun.Json.Value as Value
import qualified Parun.JsonCodec.Codec as Codec
import qualified Parun.JsonCodec.Common as Common
import qualified Parun.Oracle.Syntax.Ability as Ability
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.Aggregation as Aggregation
import qualified Parun.Types.CostChoice as CostChoice
import qualified Parun.Types.Count as Count
import qualified Parun.Types.Counterability as Counterability
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.InZone as InZone
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PrintedReplacement as PrintedReplacement
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.Scope as Scope
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.StaticAbility as StaticAbility
import qualified Parun.Types.Zone as Zone

-- | Static abilities and rules, each change of each apart; a rule beside the
-- name of its family.
partsOf :: Static.Statics -> [(String, Value.Value)]
partsOf statics =
  let granted = Codec.GrantedAbility.codec Codec.Card.codec
   in fmap
        ((,) "" . canonical . resident . slotted . amounted . operated . wrought . seized . targeted)
        ( do
            a <- Static.changes statics
            m <- Foldable.toList (StaticAbility.modifications a)
            pure (Codec.encode (Codec.StaticAbility.codec granted) a {StaticAbility.modifications = NonEmpty.singleton m})
        )
        <> ( do
               (family, rows) <- Foldable.concat (fields (Codec.encode Codec.RuleAbilities.codec (Static.rules statics)))
               row <- elements rows
               pure (family, canonical (resident row))
           )

-- | One keyword, whatever order its payload's filters are written in.
keyword :: Keyword.Keyword -> Value.Value
keyword = canonical . Codec.encode Codec.Keyword.codec

-- | An ability as JSON, with what card data may write in more than one way
-- written in one.
said :: Ability.Ability -> Value.Value
said a =
  let granted = Codec.GrantedAbility.codec Codec.Card.codec
      -- The name another ability calls it by is no part of what it says.
      replacement r = Codec.encode (Codec.PrintedReplacement.codec Codec.Card.codec granted (Codec.Effect.codec Codec.Card.codec granted)) r {PrintedReplacement.name = Nothing}
   in canonical . slotted . amounted . operated . wrought . seized . targeted $ case a of
        Ability.Keywords ks -> Value.array (List.sort (fmap (Codec.encode Codec.Keyword.codec) ks))
        Ability.Enchant slot -> Codec.encode Codec.TargetSlot.codec slot
        Ability.Spell m -> Codec.encode (Codec.Modal.codec Codec.Card.codec granted) m
        Ability.Conceded m -> Value.array [Value.string "conceded", Codec.encode (Codec.Modal.codec Codec.Card.codec granted) m]
        Ability.Priced costs m -> Value.array (Codec.encode (Codec.Modal.codec Codec.Card.codec granted) m : fmap (Codec.encode (Codec.Cost.codec Codec.Keyword.codec)) costs)
        Ability.Activated x -> Codec.encode (Codec.ActivatedAbility.codec Codec.Card.codec granted) x {ActivatedAbility.name = fmap (const Ability.itself) (ActivatedAbility.name x)}
        Ability.Triggered x -> Codec.encode (Codec.TriggeredAbility.codec Codec.Card.codec granted) x
        Ability.Static x -> Value.string (show (partsOf x))
        Ability.Entering x -> replacement x
        Ability.Replacing xs -> Value.array (fmap replacement xs)
        Ability.Defining p t -> Value.array (fmap (maybe (Value.string "") (Codec.encode Codec.Quantity.codec)) [p, t])
        Ability.Rule _ | Ability.Rule x <- Ability.renamed (const Ability.itself) a -> Codec.encode Codec.PlayerStaticAbility.codec x
        Ability.Rule x -> Codec.encode Codec.PlayerStaticAbility.codec x
        -- The options of a choice are in no order that means anything.
        Ability.Additional (Cost.Paid cs) -> Value.array (fmap (Codec.encode (Codec.CostComponent.codec Codec.Keyword.codec)) cs)
        Ability.Additional (Cost.OneOf (CostChoice.MkCostChoice cs)) -> Value.array (List.sort (fmap (canonical . Codec.encode (Codec.Cost.codec Codec.Keyword.codec)) (NonEmpty.toList cs)))
        Ability.Additional (Cost.Optional c) -> Codec.encode Codec.OptionalCost.codec c
        -- The slot is the spell's, which this ability does not hold.
        Ability.Costing r -> renamed (foldMap (\slot -> [(Text.unpack (SlotName.unwrap slot), "target")]) (Pricing.counted r)) (Codec.encode Codec.CostReduction.codec r)
        Ability.Alternative c -> Codec.encode Codec.AlternativeCost.codec c
        Ability.Restricted rs -> Value.array (List.sort (fmap (Codec.encode Codec.CastingRestriction.codec) rs))
        Ability.Permitted p -> Codec.encode Codec.CastingPermission.codec p
        Ability.Commanding -> Value.string "commander"
        Ability.Building rs -> Codec.encode (Common.set Codec.DeckRule.codec) rs
        Ability.Banned -> Value.string "banned"
        Ability.Limited n -> Codec.encode Codec.DeckLimit.codec n
        Ability.Intense n -> Value.array [Value.string "intensity", Value.integer (toInteger n)]
        Ability.Least n -> Value.array [Value.string "minimumX", Value.integer (toInteger n)]
        Ability.Opening h -> Codec.encode (Codec.HandAction.codec Codec.Card.codec) h
        Ability.Joined _ -> Value.array (fmap said (Foldable.concat (Ability.spread a)))
        Ability.Section _ _ -> Value.array (fmap said (Foldable.concat (Ability.spread a)))
        Ability.Uncounterable x -> Codec.encode Codec.Counterability.codec (Counterability.CantBeCountered x)

-- | An ability with the target slots of each mode in it, a quoted ability's and a
-- token's among them, named by the order its instructions mention them in, the
-- names meaning nothing.
targeted :: Value.Value -> Value.Value
targeted = snd . numbered

-- | 'targeted', and how many modes deep the value is, which tells a mode's slots
-- from those of a mode around it.
numbered :: Value.Value -> (Integer, Value.Value)
numbered value =
  let depth :: [(Integer, a)] -> Integer
      depth = Foldable.foldl' (\n (m, _) -> max n m) 0
   in case value of
        Value.Array (Array.MkArray vs) -> let inner = fmap numbered vs in (depth inner, Value.array (fmap snd inner))
        Value.Object (Object.MkObject ps) ->
          let inner = fmap (\(Pair.MkPair k v) -> let (n, x) = numbered v in (n, Pair.MkPair k x)) ps
              whole = Object.MkObject (fmap snd inner)
           in case fields (Value.Object whole) >>= \fs -> (,) <$> (lookup "targetSlots" fs >>= fields) <*> lookup "clauses" fs of
                Just (slots, instructions) ->
                  let below = depth inner
                      mentioned = filter (\t -> Foldable.elem t (fmap fst slots)) (strings instructions)
                      names = zip (ListUtils.nubOrd (mentioned <> fmap fst slots)) (fmap (\n -> "target " <> show below <> "." <> show n) [1 :: Integer ..])
                   in (below + 1, renamed names (Value.Object whole))
                Nothing -> (depth inner, Value.Object whole)
        _ -> (0, value)

-- | Every string in a value, in order.
strings :: Value.Value -> [String]
strings v = case v of
  Value.Array (Array.MkArray vs) -> foldMap strings vs
  Value.Object (Object.MkObject ps) -> foldMap (\(Pair.MkPair _ x) -> strings x) ps
  _ -> foldMap pure (textOf v)

-- | A value with its strings and a slot's key renamed as given.
renamed :: [(String, String)] -> Value.Value -> Value.Value
renamed names v = case v of
  Value.Array (Array.MkArray vs) -> Value.array (fmap (renamed names) vs)
  Value.Object (Object.MkObject ps) ->
    Value.Object
      ( Object.MkObject
          ( fmap
              ( \(Pair.MkPair k x) -> case fields x of
                  Just slots | String.unwrap k == Text.pack "targetSlots" -> Pair.MkPair k (object (fmap (\(slot, y) -> (Maybe.fromMaybe slot (lookup slot names), renamed names y)) slots))
                  _ -> Pair.MkPair k (renamed names x)
              )
              ps
          )
      )
  _ -> Maybe.maybe v Value.string (textOf v >>= \t -> lookup t names)

-- | An ability with permanents bound only for a player to gain control of them, no
-- other words reading the slot, as those gained; and with a pick made only for
-- the instruction after it as that instruction's own.
seized :: Value.Value -> Value.Value
seized whole =
  let named = strings whole
      once slot = Foldable.length (filter (== slot) named) == 2
      within v = case v of
        Value.Array (Array.MkArray vs) -> Value.array (taking (fmap within vs))
        Value.Object (Object.MkObject ps) -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (within x)) ps))
        _ -> v
      taking vs = case vs of
        bound : gained : rest
          | tagOf bound == Just "BindObjects",
            tagOf gained == Just "GainControl",
            Just binding <- fields bound >>= lookup "value" >>= fields,
            Just fs <- fields gained >>= lookup "value" >>= fields,
            Just objects <- lookup "objects" binding,
            Just slot <- lookup "slot" binding >>= textOf,
            lookup "ref" fs == Just (tagged "InSlot" (Value.string slot)),
            once slot ->
              tagged "GainControl" (object (("ref", objects) : filter ((/= "ref") . fst) fs)) : taking rest
        chosen : done : rest
          | tagOf chosen == Just "ChoosePermanents",
            Just choice <- fields chosen >>= lookup "value" >>= fields,
            Just slot <- lookup "slot" choice >>= textOf,
            Just picks <- lookup "permanents" choice,
            Foldable.length choice == 2 + Foldable.length (lookup "act" choice),
            -- What the instruction could not be done to is not offered for it
            -- either way (CR 608.2d).
            lookup "act" choice == act done,
            once slot,
            Just folded <- doneTo done slot (tagged "ChosenPermanents" picks) ->
              folded : taking rest
        v : rest -> v : taking rest
        [] -> []
      act v = do
        fs <- fields v >>= lookup "value" >>= fields
        case tagOf v of
          Just "PutCounters" -> fmap (\kind -> object [("PutCounter", kind)]) (lookup "kind" fs)
          Just "MoveToZone" | lookup "zone" fs == Just (Value.string "Exile") -> Just (Value.string "Exile")
          _ -> Nothing
      doneTo v slot picks = do
        t <- tagOf v
        value <- fields v >>= lookup "value"
        let held = tagged "InSlot" (Value.string slot)
        case fields value of
          _ | t == "Untap" -> Monad.guard (value == held) *> Just (tagged t picks)
          Just fs | Foldable.elem t ["MoveToZone", "PutCounters", "Tap"] -> Monad.guard (lookup "ref" fs == Just held) *> Just (tagged t (object (("ref", picks) : filter ((/= "ref") . fst) fs)))
          _ -> Nothing
   in within whole

-- | An ability with the number an instruction keeps of what it did as a count of
-- what it did it to, and such a count without what the instruction itself says of
-- each: "destroy all creatures" destroys nothing else.
wrought :: Value.Value -> Value.Value
wrought whole =
  let within v = case v of
        Value.Array (Array.MkArray vs) -> v : Foldable.concatMap within vs
        Value.Object (Object.MkObject ps) -> v : Foldable.concatMap (\(Pair.MkPair _ x) -> within x) ps
        _ -> [v]
      done = Maybe.mapMaybe (\v -> (,) <$> tagOf v <*> (fields v >>= lookup "value" >>= fields)) (within whole)
      noFilter = tagged "And" (Value.array [])
      conjuncts f = maybe [f] (Foldable.concatMap conjuncts) (members "And" f)
      -- What was put into a graveyard may be fewer than what was destroyed (CR
      -- 614.6), which is the number kept.
      entire fs = Foldable.all ((== Just "Destroyed") . tagOf) (lookup "permanents" fs)
      -- The number's slot, with the slot of the things numbered and which count.
      numbers = Maybe.mapMaybe numberOf done
      numberOf (t, fs) = case t of
        "Destroy" -> do
          slot <- Monad.guard (entire fs) *> lookup "slot" fs
          Just (slot, (maybe slot (Maybe.fromMaybe slot . (fields Monad.>=> lookup "value")) (lookup "permanents" fs), noFilter))
        "Mill" -> do
          tally <- lookup "tally" fs >>= fields
          slot <- lookup "slot" tally
          (,) slot . (,) (Maybe.fromMaybe slot (lookup "slot" fs)) <$> lookup "filter" tally
        _ -> Nothing
      -- What was discarded, drawn, sacrificed or moved, whose number is asked for
      -- by name.
      named = Maybe.mapMaybe (\(t, fs) -> lookup t [("These", "discarded"), ("Counted", "discarded"), ("Draw", "counted"), ("PlayerSacrifices", "permanents"), ("MoveToZone", "slot"), ("Tap", "tapped")] >>= flip lookup fs) done
      -- What the target slot of that name says each of its objects is.
      aimed slot = do
        slots <- Maybe.mapMaybe (\v -> fields v >>= lookup "targetSlots" >>= fields) (within whole)
        target <- foldMap pure (textOf slot >>= flip lookup slots >>= fields)
        foldMap conjuncts (lookup "filter" target) <> (Monad.guard (lookup "pool" target == Just (tag "Creatures")) *> [tagged "HasCardType" (Value.string "Creature")])
      saidOf ref = case fields ref >>= lookup "value" of
        Just x
          | tagOf ref == Just "InSlot" -> aimed x
          | tagOf ref == Just "EachMatching" -> conjuncts x
          | tagOf ref == Just "EachCardInGraveyard" -> foldMap conjuncts (fields x >>= lookup "filter")
        _ -> []
      already = Maybe.mapMaybe alreadyOf done
      alreadyOf (t, fs) = case t of
        "Destroy" -> do
          slot <- (lookup "permanents" fs >>= fields >>= lookup "value") Applicative.<|> lookup "slot" fs
          (,) slot . saidOf <$> lookup "ref" fs
        "MoveToZone" -> (,) <$> lookup "slot" fs <*> fmap saidOf (lookup "ref" fs)
        "PlayerSacrifices" -> (,) <$> lookup "permanents" fs <*> fmap conjuncts (lookup "filter" fs)
        _ -> Nothing
      counting (slot, f) = shorn (object [("aggregation", tag "Members"), ("filter", f), ("scope", tagged "OverBound" slot)])
      shorn count = tagged "Count" . Maybe.fromMaybe count $ do
        fs <- fields count
        scope <- lookup "scope" fs
        Monad.guard (Foldable.elem (tagOf scope) [Just "OverBound", Just "OverBoundBeforeMove"])
        slot <- fields scope >>= lookup "value"
        f <- lookup "filter" fs
        let told = fmap canonical (tagged "IsBound" slot : Foldable.concat (Maybe.maybeToList (lookup slot already)))
            asked = filter (\c -> Foldable.notElem (canonical c) told) (conjuncts f)
        Just (object (("filter", tagged "And" (Value.array asked)) : filter ((/= "filter") . fst) fs))
      -- The number's own slot is then no one's.
      rid t v = case t of
        "Destroy"
          | Just fs <- fields v,
            entire fs,
            Just slot <- lookup "slot" fs ->
              object ((if Maybe.isJust (lookup "permanents" fs) then id else (("permanents", tagged "Destroyed" slot) :)) (filter ((/= "slot") . fst) fs))
        "Mill"
          | Just fs <- fields v,
            Just tally <- lookup "tally" fs >>= fields ->
              object ((if Maybe.isJust (lookup "slot" fs) then id else (foldMap (\slot -> [("slot", slot)]) (lookup "slot" tally) <>)) (filter ((/= "tally") . fst) fs))
        _ -> v
      along v = case v of
        Value.Array (Array.MkArray vs) -> Value.array (fmap along vs)
        Value.Object (Object.MkObject ps) -> case (tagOf v, fields v >>= lookup "value") of
          (Just "InSlot", Just slot) | Just number <- lookup slot numbers -> counting number
          (Just "BoundCount", Just slot) | Foldable.elem slot named -> counting (slot, noFilter)
          (Just "Count", Just count) -> shorn (along count)
          (Just t, Just x) -> tagged t (along (rid t x))
          _ -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (along x)) ps))
        _ -> v
   in along whole

-- | An ability with the slots its own instructions put cards in named by their
-- order, the names meaning nothing, and one no other words read left out.
slotted :: Value.Value -> Value.Value
slotted value =
  let within v = case v of
        Value.Array (Array.MkArray vs) -> v : Foldable.concatMap within vs
        Value.Object (Object.MkObject ps) -> v : Foldable.concatMap (\(Pair.MkPair _ x) -> within x) ps
        _ -> [v]
      every = within value
      slotOf v = do
        t <- tagOf v
        Monad.guard (Foldable.elem t ["LookAt", "Reveal", "MoveToZone", "Create", "CreateCopy", "OfferCast", "ShuffleIntoLibrary", "Cloak", "Mill", "Clash", "Conjure", "FlipCoin", "RollDie", "BindObjects", "ChoosePermanents", "ForEach", "Search"])
        slot <- fields v >>= lookup "value" >>= fields >>= lookup "slot"
        Monad.guard (Foldable.notElem slot (fmap (Value.string . Text.unpack . SlotName.unwrap) [Target.selfSlot, Target.becameSlot, Target.youSlot, Target.xSlot]))
        Just (t, slot)
      -- What else names a slot: the cards discarded, and those a search found in a
      -- hand.
      asideOf v = do
        t <- foldMap pure (tagOf v)
        (_, key) <- filter ((== t) . fst) [("These", "discarded"), ("Counted", "discarded"), ("Search", "handSlot"), ("Destroy", "permanents"), ("Destroy", "buried"), ("PlayerSacrifices", "permanents"), ("PlayerSacrifices", "buried"), ("Draw", "counted"), ("Tap", "tapped")]
        slot <- foldMap pure (fields v >>= lookup "value" >>= fields >>= lookup key >>= inner)
        [(t, slot)]
      -- What was destroyed is held by the way it went.
      inner x = if Maybe.isJust (textOf x) then Just x else fields x >>= lookup "value"
      bound = Maybe.mapMaybe slotOf every <> Foldable.concatMap asideOf every
      -- A look has a slot whether or not anything reads it.
      idle slot = Foldable.notElem ("LookAt", slot) bound && Foldable.length (filter (== slot) every) == Foldable.length (filter ((== slot) . snd) bound)
      names = zip (ListUtils.nubOrd (filter (not . idle) (fmap snd bound))) (fmap (\n -> Value.string ("slot " <> show n)) [1 :: Integer ..])
      ordering v = case v of
        Value.String _ -> Maybe.fromMaybe v (lookup v names)
        Value.Array (Array.MkArray vs) -> Value.array (fmap ordering vs)
        Value.Object (Object.MkObject ps) -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (ordering x)) (filter (\(Pair.MkPair k x) -> not (Foldable.elem (String.unwrap k) (fmap Text.pack ["slot", "discarded", "handSlot", "permanents", "buried", "counted", "tapped"]) && Foldable.any (\slot -> idle slot && Foldable.elem slot (fmap snd bound)) (inner x))) ps)))
        _ -> v
   in ordering value

-- | An ability with the slots its own instructions hold amounts in named by their
-- order, and whether each is a tally, the names meaning nothing. Only an amount read is renamed, since a kind
-- of counter may have the slot's name.
amounted :: Value.Value -> Value.Value
amounted value =
  let boundIn v = case v of
        Value.Array (Array.MkArray vs) -> foldMap boundIn vs
        Value.Object (Object.MkObject ps) -> (Monad.guard (tagOf v == Just "BindAmount") *> foldMap pure (fields v >>= lookup "value" >>= fields >>= \fs -> fmap (flip (,) (maybe False natural (lookup "quantity" fs))) (lookup "slot" fs))) <> foldMap (\(Pair.MkPair _ x) -> boundIn x) ps
        _ -> []
      names = zipWith (\(slot, tally) n -> (slot, Value.string ((if tally then "tally " else "amount ") <> show n))) (ListUtils.nubOrdOn fst (boundIn value)) [1 :: Integer ..]
      named v = case v of
        Value.Array (Array.MkArray vs) -> Value.array (fmap named vs)
        Value.Object (Object.MkObject ps) -> case fields v of
          Just fs
            | tagOf v == Just "InSlot", Just slot <- lookup "value" fs, Just name <- lookup slot names -> tagged "InSlot" name
            | tagOf v == Just "BindAmount", Just inner <- lookup "value" fs >>= fields -> tagged "BindAmount" (object (fmap (\(k, x) -> (k, if k == "slot" then Maybe.fromMaybe x (lookup x names) else named x)) inner))
          _ -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (named x)) ps))
        _ -> v
   in if Foldable.null names then value else named value

-- | The equivalences 'said' applies, innermost first. Everything here goes
-- unchecked, so each is two ways to write one thing, never two things.
canonical :: Value.Value -> Value.Value
canonical value = case value of
  Value.Array (Array.MkArray vs) -> Value.array (layered (Foldable.concatMap (copies . canonical) vs))
  Value.Object (Object.MkObject ps) -> settled (fmap (\(Pair.MkPair k v) -> (Text.unpack (String.unwrap k), ordered (String.unwrap k) (canonical v))) ps)
  -- A slot's name for the value of X, which cards write in either case.
  Value.String t | Text.toLower (String.unwrap t) == Text.pack "x" -> Value.string "X"
  _ -> value

-- | Changes made to one object at once, for as long, in the order their layers
-- apply (CR 613.1), whatever order they are said in; those of one layer stay as
-- they are, and a choice they read comes first.
layered :: [Value.Value] -> [Value.Value]
layered vs =
  let change v = do
        fs <- Monad.guard (tagOf v == Just "ModifyTarget") *> fields v >>= lookup "value" >>= fields
        layer <- lookup "modification" fs >>= tagOf
        Just (filter ((/= "modification") . fst) fs, layerOf layer)
      choosing v = tagOf v == Just "ChooseQuality"
      turning with run =
        (lookup "ref" with >>= tagOf) == Just "EachMatching"
          && ( Foldable.any (\t -> Foldable.elem t (strings (object with))) ["Not", "HasColor", "Measures", "HasKeyword"]
                 || (Foldable.any (\t -> Foldable.elem t (strings (object with))) ["HasCardType", "HasSubtype"] && Foldable.elem "Replace" (Foldable.concatMap strings run))
             )
      together with v = choosing v || fmap fst (change v) == Just with
   in case vs of
        [] -> []
        v : rest -> case Maybe.mapMaybe change (take 1 (dropWhile choosing vs)) of
          (with, _) : _
            | (run, others) <- List.span (together with) vs,
              Foldable.length (filter choosing run) < 2 ->
                let (choices, changes) = List.partition choosing run
                    sorted = List.sortOn (maybe 0 snd . change)
                    -- A change that what a description takes in turns on (CR
                    -- 611.2c) is made last, and has to be.
                    settledOrder = case List.unsnoc changes of
                      Just (front, final) | turning with run -> sorted front <> [final]
                      _ -> sorted changes
                 in choices <> settledOrder <> layered others
          _ -> v : layered rest

-- | Where in CR 613.1's order the kind of change of that name applies.
layerOf :: String -> Int
layerOf name
  | Foldable.elem name ["CardType", "LoseCardType", "CreatureSubtype", "LandSubtype", "Subtype", "RemoveSubtype", "ChosenSubtype", "AddEverySubtype", "LoseEverySubtype", "AddSupertype", "RemoveSupertype"] = 4
  | Foldable.elem name ["Colors", "ChosenColor"] = 5
  | name == "SetBasePowerToughness" = 7
  | name == "ModifyPowerToughness" = 8
  | name == "SwitchPowerToughness" = 9
  | otherwise = 6

-- | Subtypes in one order, which means nothing (CR 205.3), and restrictions on
-- activating, each of which must hold.
ordered :: Text.Text -> Value.Value -> Value.Value
ordered key v = case v of
  Value.Array (Array.MkArray vs) | Foldable.elem key (fmap Text.pack ["subtypes", "restrictions"]) -> Value.array (List.sort vs)
  _ -> v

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
      planeswalker = tagged "HasCardType" (Value.string "Planeswalker")
      -- What a default already says: an ability is about its source, and an
      -- empty conjunction asks nothing.
      kept = filter (\(k, v) -> v /= tag "Self" && v /= emptyAnd && not (graveyard k v) && not (exiled k v) && not (yours k v)) ps
      -- What this put in exile comes out of it, or is another object by now (CR
      -- 400.7).
      exiled k v = k == "origin" && v == Value.string "Exile" && lookup "zone" ps == Just (Value.string "Battlefield") && Maybe.isJust (lookup "ref" ps >>= tagOf) && lookup "ref" ps /= Just (tagged "InSlot" (Value.string "self"))
      -- CR 110.2a's default.
      yours k v = k == "under" && Foldable.elem v (fmap (\t -> tagged t (tagged "InSlot" (Value.string "you"))) ["Instructed", "Under"]) || k == "riders" && v == object []
      -- A card targeted in a graveyard comes out of it.
      graveyard k v = k == "origin" && v == Value.string "Graveyard" && lookup "ref" ps /= Just (tagged "InSlot" (Value.string "self"))
      fighting v = Foldable.elem v [tag "IsAttacking", tag "IsBlocking"] || Foldable.elem (tagOf v) (fmap Just ["HasBlockStatus", "IsBlockPartnerOf", "IsAttackingPlayer", "IsAttackingPlaneswalker"]) || Foldable.any (\vs -> not (Foldable.null vs) && Foldable.all fighting vs) (members "Or" v)
   in case (lookup "type" ps >>= textOf, lookup "value" ps) of
        (Just "And", Just (Value.Array (Array.MkArray vs))) ->
          let flat = ListUtils.nubOrd (Foldable.concatMap (\v -> Maybe.fromMaybe [v] (members "And" v)) vs)
              -- A filter over permanents looks at the battlefield anyway (CR 109.2).
              placed = filter (/= tagged "IsInZone" (Value.string "Battlefield")) flat
              -- Only a creature attacks or blocks (CR 508.1a, CR 509.1a).
              asked = if Foldable.any fighting placed then List.delete creature placed else placed
              -- What an Equipment or an Aura on a creature or a planeswalker is
              -- attached to.
              -- "~ or another": what else is asked is so of the source.
              (mixed, rest) = List.partition ((== Just True) . fmap (Foldable.elem source) . members "Or") asked
              over = if Foldable.elem hosted asked then hosted : List.delete planeswalker (List.delete creature (List.delete hosted asked)) else asked
           in case (mixed, List.sort over) of
                ([one], _) ->
                  let others = Foldable.concatMap (filter (/= source)) (members "Or" one)
                   in tagged "Or" (Value.array (List.sort [source, settled [("type", Value.string "And"), ("value", Value.array (others <> rest))]]))
                (_, [v]) -> v
                (_, sorted) -> tagged "And" (Value.array sorted)
        -- What is so of each of several is so of any.
        (Just "Or", Just (Value.Array (Array.MkArray vs)))
          | v : rest@(_ : _) <- fmap (\x -> Maybe.fromMaybe [x] (members "And" x)) vs,
            shared@(_ : _) <- filter (\c -> Foldable.all (Foldable.elem c) rest) v,
            Foldable.notElem source shared ->
              settled [("type", Value.string "And"), ("value", Value.array (shared <> [settled [("type", Value.string "Or"), ("value", Value.array (fmap (\cs -> settled [("type", Value.string "And"), ("value", Value.array (cs List.\\ shared))]) (v : rest)))]]))]
        -- "~ or another": the source being either, the rest need not be others.
        (Just "Or", Just (Value.Array (Array.MkArray vs))) ->
          let another v = case members "And" v of
                Just fs | Foldable.elem source vs -> settled [("type", Value.string "And"), ("value", Value.array (List.delete (tagged "Not" source) fs))]
                _ -> v
           in tagged "Or" (Value.array (List.sort (fmap another vs)))
        (Just "IsHostOfSource", Nothing) -> hosted
        -- A card written out to be conjured is the one of its name.
        (Just "Written", Just (Value.Array (Array.MkArray vs)))
          | Just names <- traverse (fields Monad.>=> lookup "faces" Monad.>=> Maybe.listToMaybe . elements Monad.>=> fields Monad.>=> lookup "name") vs ->
              tagged "Reference" . object . pure . (,) "filter" $ case fmap (tagged "HasName") names of
                [f] -> f
                fs -> settled [("type", Value.string "Or"), ("value", Value.array fs)]
        (Just "IsBound", Just v) | v == Value.string "self" -> source
        -- Every number is whole (CR 107.1).
        (Just "Compares", Just v)
          | Just fs <- fields v,
            Just comparison <- lookup "comparison" fs >>= textOf,
            Just (loose, step) <- lookup comparison [("LessThan", ("AtMost", -1)), ("GreaterThan", ("AtLeast", 1))],
            k : _ <- filter (\n -> lookup "threshold" fs == Just (tagged "Literal" (Value.integer n))) [-30 .. 30] ->
              settled [("type", Value.string "Compares"), ("value", object (("comparison", Value.string loose) : ("threshold", tagged "Literal" (Value.integer (k + step))) : filter (\(key, _) -> Foldable.notElem key ["comparison", "threshold"]) fs))]
        -- One more than another number, at least, is more than it.
        (Just "Compares", Just v)
          | Just fs <- fields v,
            lookup "comparison" fs == Just (Value.string "AtLeast"),
            Just more <- lookup "threshold" fs,
            tagOf more == Just "Plus",
            Just sum_ <- fields more >>= lookup "value" >>= fields,
            lookup "right" sum_ == Just (tagged "Literal" (Value.integer 1)),
            Just left <- lookup "left" sum_ ->
              settled [("type", Value.string "Compares"), ("value", object (("comparison", Value.string "GreaterThan") : ("threshold", left) : filter (\(key, _) -> Foldable.notElem key ["comparison", "threshold"]) fs))]
        -- The source's own number.
        (Just "Compares", Just v) | v /= sourced v -> settled [("type", Value.string "Compares"), ("value", sourced v)]
        -- A count is never below zero.
        (Just "Compares", Just v)
          | Just fs <- fields v,
            lookup "comparison" fs == Just (Value.string "AtMost"),
            lookup "threshold" fs == Just (tagged "Literal" (Value.integer 0)),
            Just measured <- lookup "measured" fs,
            natural measured ->
              settled [("type", Value.string "Compares"), ("value", object (("comparison", Value.string "Exactly") : filter ((/= "comparison") . fst) fs))]
        -- What the source is attached to (CR 303.4m), by either name.
        (Just "Attached", Nothing) -> tagged "Matching" hosted
        (Just "Relative", Just v) | v == Value.string "You" -> tagged "InSlot" (Value.string "you")
        (Just "EachPlayerExcept", Just v) | v == Value.string "you" -> tagged "Relative" (Value.string "AnotherPlayer")
        -- Text that names one player there names every one the slot holds.
        (Just "PlayerSacrifices", Just v) | Just fs <- fields v, Just who <- lookup "players" fs, tagOf who == Just "InSlot", who /= tagged "InSlot" (Value.string "you") -> tagged "PlayerSacrifices" (object (fmap (\(k, x) -> if k == "players" then (k, object (("type", Value.string "EachInSlot") : filter ((/= "type") . fst) (Foldable.concat (fields x)))) else (k, x)) fs))
        -- One chosen among the cards of a slot, by either name.
        (Just "OneChosenAmong", Just v) | tagOf v == Just "EachCardFromAmong", Just x <- fields v >>= lookup "value" -> tagged "ChosenCardFromAmong" x
        -- The one player "you" names, likewise.
        (Just "EachInSlot", Just v) | v == Value.string "you" -> tagged "InSlot" v
        (Just "EachMatching", Just v) | v == source -> tagged "InSlot" (Value.string "self")
        (Just "Matching", Just v) | v == source -> tag "Self"
        -- The spells someone cast this turn, by either name (CR 601.2a).
        (Just "SpellsCast", Just v)
          | Just [("player", who)] <- fields v,
            Just theirs <- caster who ->
              tagged "Count" (object [("aggregation", tag "Members"), ("filter", theirs), ("scope", tagged "InHistory" (tagged "SpellCast" (Value.string "ThisTurn")))])
        -- The total over the one object a slot holds is that object's.
        (Just "Count", Just v)
          | Just fs <- fields v,
            Just measure <- lookup "aggregation" fs >>= fields >>= lookup "value",
            Foldable.elem (tagOf measure) (fmap Just ownNumbers),
            lookup "aggregation" fs == Just (tagged "Total" measure),
            Just slot <- lookup "scope" fs >>= fields >>= lookup "value",
            lookup "scope" fs == Just (tagged "OverBound" slot),
            Foldable.elem (lookup "filter" fs) [Just (tagged "IsBound" slot), Nothing] ->
              tagged "AgainstSlot" (object [("quantity", measure), ("slot", slot)])
        -- No token leaves a graveyard (CR 111.8).
        (Just "LeavesZone", Just v)
          | Just fs <- fields v,
            lookup "from" fs == Just (Value.string "Graveyard"),
            Just f <- lookup "card" fs >>= fields >>= lookup "value" ->
              let cards = maybe (if f == tagged "Not" (tag "IsToken") then [] else [f]) (filter (/= tagged "Not" (tag "IsToken"))) (members "And" f)
               in tagged "LeavesZone" (object (("card", tagged "Matching" (settled [("type", Value.string "And"), ("value", Value.array cards)])) : filter ((/= "card") . fst) fs))
        -- One player a slot holds is that player.
        (Just "Players", Just v) | Just [("players", one)] <- fields v, tagOf one == Just "InSlot" -> one
        -- An emblem has no name (CR 114.3).
        (Just "CreateEmblem", Just v) | Just fs <- fields v, v /= unnamed v -> tagged "CreateEmblem" (unnamed (object fs))
        -- What an instruction's source measures is read against the source.
        (Just t, Just v) | Foldable.elem t ["Draw", "DealDamage", "GainLife", "LoseLife", "Create", "AddMana", "Mill", "BindAmount", "PutCounters", "RemoveCounters"], v /= sourced v -> tagged t (sourced v)
        (Just "RemoveCounters", Just v)
          | Just fs <- fields v,
            lookup "whichPermanent" fs == Just source,
            Just kind <- lookup "kind" fs >>= fields >>= lookup "value" ->
              tagged "RemoveCountersFromThis" (object (("kind", kind) : filter (\(k, x) -> k == "count" || k == "spread" && x == Value.string "FromAmongAtLeast") fs))
        -- A permanent that is a creature is a creature.
        _
          | Foldable.elem (lookup "pool" ps) (fmap (Just . tag) ["Permanents", "Creatures"]),
            Just f <- lookup "filter" ps,
            let fs = Maybe.fromMaybe [f] (members "And" f),
            Foldable.elem creature fs ->
              settled (("pool", tag "Creatures") : fmap ((,) "filter") (Maybe.maybeToList (conjoined (List.delete creature fs))) <> filter (\(k, _) -> Foldable.notElem k ["pool", "filter"]) ps)
        -- The name of an ability held inside what creates it means nothing.
        (Just "ArmDelayedTrigger", Just v) | Just fs <- fields v, Just _ <- lookup "ability" fs -> tagged "ArmDelayedTrigger" (object (filter ((/= "name") . fst) fs))
        _ | Just others <- qualified ps -> settled others
        -- Only its controller sacrifices a permanent (CR 701.21a).
        (Just "Sacrifice", Just v) | Just fs <- fields v -> tagged "Sacrifice" (object (fmap (fmap unheld) fs))
        _ -> object (if Foldable.elem "type" (fmap fst ps) then ps else fmap (joined . fmap worked) kept)

-- | Whose a spell that player cast was.
caster :: Value.Value -> Maybe Value.Value
caster who =
  let held relation = tagged "HeldBy" (object [("holder", Value.string "Controller"), ("relation", relation)])
   in case (tagOf who, fields who >>= lookup "value") of
        (Just "Candidate", _) -> Just (tagged "HeldByRecipient" (Value.string "Controller"))
        (Just "InSlot", Just slot)
          | slot == Value.string "you" -> Just (held (Value.string "You"))
          | otherwise -> Just (tagged "HeldByBound" (object [("holder", Value.string "Controller"), ("slot", slot)]))
        (Just "Relative", Just relation) -> Just (held relation)
        _ -> Nothing

-- | Whether a number is of things counted, so never below zero: the total or the
-- greatest of a power may be (CR 107.1b), and so may an amount bound earlier.
natural :: Value.Value -> Bool
natural q = case tagOf q of
  Just "AgainstSlot" -> maybe False natural (fields q >>= lookup "value" >>= fields >>= lookup "quantity")
  Just "InSlot" -> maybe False (List.isPrefixOf "tally ") (fields q >>= lookup "value" >>= textOf)
  Just "Count" -> case fields q >>= lookup "value" >>= fields >>= lookup "aggregation" of
    Just a | Foldable.elem (tagOf a) [Just "Total", Just "Greatest"] -> maybe False natural (fields a >>= lookup "value")
    _ -> True
  Just t -> Foldable.elem t ["TimesPaid", "CastUsing", "HasPlayerDesignation", "IsMonarch", "LifeChanged", "AttackersDeclaredThisTurn", "CardsDrawn", "LandsPlayedThisTurn", "CrimesCommittedThisTurn", "HasDesignation", "HasDaytime", "PartySize", "DungeonsCompleted", "ObjectCounters", "ObjectCountersOfAnyKind", "ManaSpent", "WasBound", "TributeWasPaid", "Speed", "SpellsCastUsingThisTurn", "TagWasSpent", "WasAttacking", "WasToken"]
  Nothing -> False

-- | A rule or change on the source, or on what it is attached to, while that is
-- so of it, as one on such an object (CR 611.3a): "as long as ~ is equipped".
qualified :: [(String, Value.Value)] -> Maybe [(String, Value.Value)]
qualified ps = do
  affected <- lookup "affected" ps
  let source = tag "IsSource"
      hosted = tagged "HasAttached" source
      described = case tagOf affected of
        Just "Self" -> [source]
        Just "Matching" -> foldMap (\f -> Maybe.fromMaybe [f] (members "And" f)) (fields affected >>= lookup "value")
        _ -> []
      -- The one object it is about, and what the gate asks of it.
      asked comparison k gate = do
        fs <- fields gate >>= lookup "value" >>= fields
        Monad.guard (tagOf gate == Just "Compares" && lookup "comparison" fs == Just (Value.string comparison) && lookup "threshold" fs == Just (tagged "Literal" (Value.integer k)))
        counted <- lookup "measured" fs
        Monad.guard (tagOf counted == Just "Count")
        count <- fields counted >>= lookup "value" >>= fields
        zone <- lookup "scope" count >>= fields >>= lookup "value" >>= fields
        Monad.guard (lookup "zone" zone == Just (Value.string "Battlefield") && lookup "player" zone == Just (tagged "Relative" (Value.string "AnyPlayer")) && lookup "aggregation" count == Just (tag "Members"))
        conjuncts <- lookup "filter" count >>= members "And"
        one <- Foldable.find (\f -> Foldable.elem f described && Foldable.elem f [source, hosted]) conjuncts
        Just (List.delete one conjuncts)
      gates = [("condition", asked "AtLeast" 1), ("while", asked "AtLeast" 1), ("unless", asked "Exactly" 0)]
  (key, more) <- Maybe.listToMaybe (Maybe.mapMaybe (\(key, ask) -> fmap ((,) key) (lookup key ps >>= ask)) gates)
  Just (("affected", tagged "Matching" (settled [("type", Value.string "And"), ("value", Value.array (described <> more))])) : filter (\(k, _) -> k /= "affected" && k /= key) ps)

-- | An emblem's instruction without what card data calls the emblem.
unnamed :: Value.Value -> Value.Value
unnamed v =
  let at key f x = maybe x (object . fmap (\(k, y) -> (k, if k == key then f y else y))) (fields x)
      nameless = maybe (Value.array []) (object . filter ((/= "name") . fst)) . fields
   in at "card" (at "faces" (Value.array . fmap nameless . elements)) v

-- | Conjuncts as one filter, if there are any.
conjoined :: [Value.Value] -> Maybe Value.Value
conjoined vs = case vs of
  [] -> Nothing
  _ -> Just (settled [("type", Value.string "And"), ("value", Value.array vs)])

-- | The numbers read off an object.
ownNumbers :: [String]
ownNumbers = ["Measure", "ObjectCounters", "ObjectCountersOfAnyKind"]

-- | A value with a number of the source's own written bare.
sourced :: Value.Value -> Value.Value
sourced v = case v of
  Value.Array (Array.MkArray vs) -> Value.array (fmap sourced vs)
  Value.Object (Object.MkObject ps) -> case (tagOf v, fields v >>= lookup "value" >>= fields) of
    (Just "AgainstSlot", Just fs) | lookup "slot" fs == Just (Value.string "self"), Just q <- lookup "quantity" fs, Foldable.elem (tagOf q) (fmap Just ownNumbers) -> q
    _ -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (sourced x)) ps))
  _ -> v

-- | An amount worked out first for the one instruction after it, which may
-- change its objects in more than one way, as that instruction's own; and for
-- several, in a slot of one name, which means nothing.
worked :: Value.Value -> Value.Value
worked effects = case effects of
  Value.Array (Array.MkArray (bound : used))
    | tagOf bound == Just "BindAmount",
      Just fs <- fields bound >>= lookup "value" >>= fields,
      Just slot <- lookup "slot" fs,
      Just q <- lookup "quantity" fs,
      not (Foldable.null used) && (Foldable.all ((== Just "ModifyTarget") . tagOf) used || not (Foldable.any (mentions (tagged "InSlot" slot)) (drop 1 used))) ->
        let filled v = case v of
              _ | v == tagged "InSlot" slot -> q
              Value.Array (Array.MkArray vs) -> Value.array (fmap filled vs)
              Value.Object (Object.MkObject ps) -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (filled x)) ps))
              _ -> v
         in Value.array (fmap filled used)
    | tagOf bound == Just "BindAmount",
      Just fs <- fields bound >>= lookup "value" >>= fields,
      Just slot <- lookup "slot" fs ->
        let named v = case v of
              _ | v == tagged "InSlot" slot -> tagged "InSlot" (Value.string "counted")
              Value.Array (Array.MkArray vs) -> Value.array (fmap named vs)
              Value.Object (Object.MkObject ps) -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (named x)) ps))
              _ -> v
         in Value.array (tagged "BindAmount" (object (("slot", Value.string "counted") : filter ((/= "slot") . fst) fs)) : fmap named used)
    | otherwise -> Value.array (bound : elements (worked (Value.array used)))
  _ -> effects

-- | Whether the value is anywhere in the other.
mentions :: Value.Value -> Value.Value -> Bool
mentions wanted v =
  v == wanted || case v of
    Value.Array (Array.MkArray vs) -> Foldable.any (mentions wanted) vs
    Value.Object (Object.MkObject ps) -> Foldable.any (\(Pair.MkPair _ x) -> mentions wanted x) ps
    _ -> False

-- | The number a filter compares with, by whichever name its place gives it, as
-- the amount it is; and an amount worked out last in one clause, or before a
-- look, as the next instruction's to work out, nothing changing between them.
operated :: Value.Value -> Value.Value
operated =
  let within enclosing v = case v of
        Value.Array (Array.MkArray vs) -> Value.array (fmap (within enclosing) vs)
        Value.Object (Object.MkObject ps) ->
          let named = fmap (\(Pair.MkPair k x) -> (Text.unpack (String.unwrap k), x)) ps
              here = Applicative.asum [lookup "amount" named, enclosing]
              reads_ = Foldable.any (mentions (tag "EnclosingAmount") . snd) named
              one (k, x)
                | k == "operand" = (k, operand here x)
                | k == "clauses" = (k, Value.array (onward (offered (elements (within here x)))))
                | k == "effects" = (k, Value.array (past (elements (within here x))))
                | otherwise = (k, within here x)
           in object (fmap one (filter (\(k, _) -> k /= "amount" || not reads_) named))
        _ -> v
      operand enclosing x =
        let value = fields x >>= lookup "value"
            asIs = tagged "AmountInSlot"
            against slot m = tagged "AgainstSlot" (object [("quantity", tagged "Measure" m), ("slot", slot)])
         in case (tagOf x, value) of
              (Just "EnclosingAmount", _) -> maybe x asIs enclosing
              (Just "AmountInSlot", Just slot) -> asIs (tagged "InSlot" slot)
              (Just "OfSource", Just m) -> asIs (tagged "Measure" m)
              (Just "OfSourceCounters", Just k) -> asIs (tagged "ObjectCounters" (tagged "Named" k))
              (Just "OfBound", Just v) | Just fs <- fields v, Just slot <- lookup "slot" fs, Just m <- lookup "measure" fs -> asIs (against slot m)
              (Just "Yours", Just m)
                | tagOf m == Just "LifeTotal" -> asIs (quantity (Quantity.LifeTotal yourself))
                | tagOf m == Just "CardsInHand" -> asIs (quantity (Quantity.Count Count.MkCount {Count.scope = Scope.InZone (InZone.MkInZone Zone.Hand yourself), Count.filter = Filter.And [], Count.aggregation = Aggregation.Members}))
              _ -> x
      yourself = PlayerRef.Relative PlayerRelation.You
      quantity = Codec.encode Codec.Quantity.codec
      amount v = tagOf v == Just "BindAmount"
      past vs = case vs of
        b : l : rest | amount b, tagOf l == Just "LookAt", not (Foldable.any (\slot -> mentions (tagged "InSlot" slot) l) (fields b >>= lookup "value" >>= fields >>= lookup "slot")) -> l : past (b : rest)
        v : rest -> v : past rest
        [] -> []
      -- Counters someone may remove from among permanents, for what follows where
      -- they do, are a cost they may pay (CR 118.12).
      offered cs = case cs of
        [c, d]
          | Just fs <- fields c,
            Just gs <- fields d,
            lookup "optionality" fs == Just (tag "Optional"),
            lookup "ifTaken" gs == Just (tagged "AnyTaken" (Value.array [Value.integer 0])),
            Just [e] <- fmap elements (lookup "effects" fs),
            tagOf e == Just "RemoveCountersAmong",
            Just r <- fields e >>= lookup "value" >>= fields,
            Just n <- lookup "count" r >>= fields >>= lookup "value" >>= fields >>= lookup "value",
            lookup "count" r == Just (tagged "Exactly" (tagged "Literal" n)),
            Just f <- lookup "from" r >>= fields >>= lookup "value",
            lookup "from" r == Just (tagged "EachMatching" f),
            Just kind <- lookup "kind" r ->
              let removal = tagged "RemoveCounters" (object [("count", tagged "Fixed" n), ("kind", kind), ("spread", Value.string "FromAmong"), ("whichPermanent", f)])
                  cost = object [("components", Value.array [removal]), ("mana", Value.array [])]
               in [object (("payGate", object [("branch", Value.string "IfPaid"), ("cost", cost), ("payer", tagged "Relative" (Value.string "You"))]) : filter ((/= "ifTaken") . fst) gs)]
          -- A permanent someone may exile, for what follows where they don't, is
          -- likewise (CR 118.12a).
          | Just fs <- fields c,
            Just gs <- fields d,
            lookup "optionality" fs == Just (tag "Optional"),
            lookup "ifTaken" gs == Just (tagged "NoneTaken" (Value.array [Value.integer 0])),
            Just [e] <- fmap elements (lookup "effects" fs),
            tagOf e == Just "MoveToZone",
            Just r <- fields e >>= lookup "value" >>= fields,
            fmap fst (List.sortOn fst r) == ["ref", "zone"],
            lookup "zone" r == Just (Value.string "Exile"),
            Just picked <- lookup "ref" r >>= fields >>= lookup "value" >>= fields,
            fmap fst picked == ["filter"],
            fmap tagOf (lookup "ref" r) == Just (Just "ChosenPermanents"),
            Just f <- lookup "filter" picked ->
              let exile = tagged "ExilePermanents" (object [("count", Value.integer 1), ("whichPermanents", f)])
                  cost = object [("components", Value.array [exile]), ("mana", Value.array [])]
               in [object (("payGate", object [("branch", Value.string "IfNotPaid"), ("cost", cost), ("payer", tagged "Relative" (Value.string "You"))]) : filter ((/= "ifTaken") . fst) gs)]
        _ -> cs
      onward cs = case cs of
        c : d : rest
          | Just fs <- fields c,
            Just gs <- fields d,
            Maybe.isNothing (lookup "condition" gs),
            Just es <- lookup "effects" fs,
            Just later <- lookup "effects" gs,
            b : kept <- List.reverse (elements es),
            amount b ->
              let next = object (filter ((/= "effects") . fst) gs <> [("effects", Value.array (b : elements later))])
               in if Foldable.null kept && fmap fst fs == ["effects"] then onward (next : rest) else object (filter ((/= "effects") . fst) fs <> [("effects", Value.array (List.reverse kept))]) : onward (next : rest)
        c : rest -> c : onward rest
        [] -> []
   in within Nothing

-- | What a static ability's condition asks of its source's own numbers, written
-- bare: the source is on the battlefield while the ability works (CR 113.6).
resident :: Value.Value -> Value.Value
resident =
  let bare v = case v of
        Value.Array (Array.MkArray vs) -> Value.array (fmap bare vs)
        Value.Object (Object.MkObject ps)
          | tagOf v == Just "Count",
            Just fs <- fields v >>= lookup "value" >>= fields,
            Just n <- lookup "aggregation" fs >>= fields >>= lookup "value",
            Foldable.elem (tagOf n) (fmap Just ownNumbers),
            fmap tagOf (lookup "filter" fs) == Just (Just "IsSource"),
            Just place <- lookup "scope" fs >>= fields >>= lookup "value" >>= fields,
            fmap textOf (lookup "zone" place) == Just (Just "Battlefield"),
            fmap (fmap (lookup "value") . fields) (lookup "player" place) == Just (Just (Just (Value.string "AnyPlayer"))) ->
              n
          | otherwise -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (bare x)) ps))
        _ -> v
      asks v = case v of
        Value.Object (Object.MkObject ps) -> Value.Object (Object.MkObject (fmap (\(Pair.MkPair k x) -> Pair.MkPair k (if Foldable.elem (Text.unpack (String.unwrap k)) ["condition", "while"] then bare x else x)) ps))
        _ -> v
   in asks

-- | A conjunction without "you control".
unheld :: Value.Value -> Value.Value
unheld v =
  let mine = tagged "HeldBy" (object [("holder", Value.string "Controller"), ("relation", Value.string "You")])
   in case members "And" v of
        Just vs -> settled [("type", Value.string "And"), ("value", Value.array (List.delete mine vs))]
        Nothing -> v

-- | Whether the first of some instructions is done to any number picked for it,
-- none among them, and the rest so many times as it was done: ones you may follow
-- are then the same as ones you must.
unbound :: [Value.Value] -> Bool
unbound vs = case vs of
  [] -> False
  v : rest ->
    let inner = fields v >>= lookup "value" >>= fields
        picks = do
          ref <- inner >>= lookup "ref"
          Monad.guard (tagOf ref == Just "ChosenPermanents")
          fields ref >>= lookup "value" >>= fields >>= lookup "count"
        tallied = inner >>= (lookup "tapped" Monad.>=> textOf)
     in picks == Just (tag "UpTo") && Foldable.all (\e -> Foldable.any (\slot -> Foldable.elem slot (strings e)) tallied) rest

-- | Clauses in a row holding nothing but effects as one clause, where no clause
-- looks back at one by its place.
joined :: (String, Value.Value) -> (String, Value.Value)
joined (name, v) = case v of
  Value.Array (Array.MkArray vs)
    | name == "clauses",
      Just clauses <- traverse fields vs,
      Foldable.all (Foldable.all ((\key -> Foldable.elem key ["effects", "condition", "optionality"]) . fst)) clauses ->
        let told c = case c of
              [("effects", es), ("optionality", may)] | may == tag "Optional", unbound (elements es) -> [("effects", es)]
              _ -> c
            run cs = case List.span ((== ["effects"]) . fmap fst) cs of
              ([], []) -> []
              ([], c : rest) -> object c : run rest
              (plain, rest) -> object [("effects", Value.array (Foldable.concatMap (Foldable.concatMap (elements . snd)) plain))] : run rest
         in (name, Value.array (run (fmap told clauses)))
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
