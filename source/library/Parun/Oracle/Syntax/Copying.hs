{-# LANGUAGE Safe #-}

-- Copies (CR 707): what is copied, and what the copy is instead.
module Parun.Oracle.Syntax.Copying where

import qualified Control.Monad as Monad
import qualified Data.Foldable as Foldable
import qualified Data.List as List
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Conjuring as Conjuring
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Exiled as Exiled
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Mood as Mood
import qualified Parun.Oracle.Syntax.Noun as Noun
import qualified Parun.Oracle.Syntax.Number as Number
import qualified Parun.Oracle.Syntax.Picking as Picking
import qualified Parun.Oracle.Syntax.Record as Record
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Retargeting as Retargeting
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Time as Time
import qualified Parun.Oracle.Target as Target
import qualified Parun.Oracle.Trigger as Trigger
import qualified Parun.Types.AgainstSlot as AgainstSlot
import qualified Parun.Types.AsCopy as AsCopy
import qualified Parun.Types.BecomeCopy as BecomeCopy
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardName as CardName
import qualified Parun.Types.CardSelection as CardSelection
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.ChangeMode as ChangeMode
import qualified Parun.Types.CharacteristicPT as CharacteristicPT
import qualified Parun.Types.ChoosePermanents as ChoosePermanents
import qualified Parun.Types.ChosenPermanents as ChosenPermanents
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ColorScope as ColorScope
import qualified Parun.Types.ConjureCards as ConjureCards
import qualified Parun.Types.ControllerRelation as ControllerRelation
import qualified Parun.Types.CopyClause as CopyClause
import qualified Parun.Types.CopyDomain as CopyDomain
import qualified Parun.Types.CopyException as CopyException
import qualified Parun.Types.CopyOriginal as CopyOriginal
import qualified Parun.Types.CopyPart as CopyPart
import qualified Parun.Types.CopyPowerToughness as CopyPowerToughness
import qualified Parun.Types.CopyRecipient as CopyRecipient
import qualified Parun.Types.CopyStackObject as CopyStackObject
import qualified Parun.Types.CopyTargets as CopyTargets
import qualified Parun.Types.CreateCopy as CreateCopy
import qualified Parun.Types.Duration as Duration
import qualified Parun.Types.EachCardInExiledPile as EachCardInExiledPile
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EntryAttack as EntryAttack
import qualified Parun.Types.EntryRiders as EntryRiders
import qualified Parun.Types.ExiledPile as ExiledPile
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.Holder as Holder
import qualified Parun.Types.HostOfBound as HostOfBound
import qualified Parun.Types.HowMany as HowMany
import qualified Parun.Types.LibraryPlacement as LibraryPlacement
import qualified Parun.Types.ListedSupertype as ListedSupertype
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.MoveToZone as MoveToZone
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.Piling as Piling
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.PlayerScope as PlayerScope
import qualified Parun.Types.Quantity as Quantity
import qualified Parun.Types.SetBasePowerToughness as SetBasePowerToughness
import qualified Parun.Types.SetPowerToughness as SetPowerToughness
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.Supertype as Supertype
import qualified Parun.Types.TapState as TapState
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.Zone as Zone
import qualified Parun.Types.ZoneScope as ZoneScope

type Ability = GrantedAbility.GrantedAbility Card.Card

type Effect = Effect.Effect Card.Card Ability

type Exception = CopyException.CopyException Quantity.Quantity Ability

type Grammar = Grammar.Grammar Scope.Scope

type Modification = Modification.Modification Ability

-- | What the exceptions call the copy, with the verbs said of it.
data Voice = MkVoice
  { is :: String,
    has :: String,
    hasNot :: String,
    -- | "Isn't", in each way it is put.
    isNot :: [String],
    loses :: String,
    -- | None for a copy whose name no words say so.
    name :: Maybe String,
    number :: Oracle.Filter.Number
  }

-- | "It", "his", "they": a copy by a pronoun.
pronouns :: [Voice]
pronouns =
  let one whose = MkVoice {is = "it's ", has = "it has ", hasNot = "it doesn't have ", isNot = ["it isn't ", "it's not "], loses = "it loses ", name = Just (whose <> " name is "), number = Oracle.Filter.Singular}
   in one "its"
        : MkVoice {is = "they're ", has = "they have ", hasNot = "they don't have ", isNot = ["they aren't ", "they're not "], loses = "they lose ", name = Nothing, number = Oracle.Filter.Plural}
        : fmap one ["his", "her"]

-- | A copy by a noun: "the token".
nouns :: String -> String -> [Voice]
nouns one many =
  [ MkVoice {is = one <> " is ", has = one <> " has ", hasNot = one <> " doesn't have ", isNot = [one <> " isn't "], loses = one <> " loses ", name = Nothing, number = Oracle.Filter.Singular},
    MkVoice {is = many <> " are ", has = many <> " have ", hasNot = many <> " don't have ", isNot = [many <> " aren't "], loses = many <> " lose ", name = Nothing, number = Oracle.Filter.Plural}
  ]

-- | A verb whose subject was said already: "it isn't legendary and is a Mutant".
unsaid :: Oracle.Filter.Number -> Voice
unsaid n = case n of
  Oracle.Filter.Singular -> MkVoice {is = "is ", has = "has ", hasNot = "doesn't have ", isNot = ["isn't "], loses = "loses ", name = Nothing, number = n}
  Oracle.Filter.Plural -> MkVoice {is = "are ", has = "have ", hasNot = "don't have ", isNot = ["aren't "], loses = "lose ", name = Nothing, number = n}

-- | ", except it's an artifact in addition to its other types and it has haste"
-- (CR 707.9), or nothing. Given how a quoted ability is read and what may be said
-- of the copy, the first preferred.
excepting :: Grammar [Modification] -> [Voice] -> Grammar [Exception]
excepting quotation voices =
  let some (v, n) =
        (if n == (0 :: Int) then id else Scope.rarely)
          (Grammar.before ", except " (Becoming.joined apart (excepted quotation v)))
      -- Nothing said of the copy is what "it" is after it.
      within = leaving (\_ before _ -> before)
   in Grammar.choice [Grammar.exactly "" [], Grammar.admitting (const (not . Foldable.null)) (within (Reference.wanting (Grammar.choice (fmap some (zip voices [0 ..])))))]

-- | A grammar that leaves the scope as told, of what it read and the scopes
-- before and after it.
leaving :: (a -> Scope.Scope -> Scope.Scope -> Scope.Scope) -> Grammar a -> Grammar a
leaving left g =
  g
    { Grammar.parse = \s t -> fmap (\(a, after, rest) -> (a, left a s after, rest)) (Grammar.parse g s t),
      Grammar.render = \s a -> fmap (fmap (left a s)) (Grammar.render g s a)
    }

-- | Whether two exceptions in a row may be said apart: the types of one
-- description may not.
apart :: Exception -> Exception -> Bool
apart a b =
  let describing e = case e of
        CopyException.AddSupertypes _ -> True
        CopyException.CardTypes _ _ -> True
        CopyException.AddSubtypes _ -> True
        CopyException.SetSubtypes _ -> True
        _ -> False
   in not (describing a && describing b)

-- | One thing said of the copy.
excepted :: Grammar [Modification] -> Voice -> Grammar [Exception]
excepted quotation voice =
  let legendary = Set.singleton (Supertype.Listed ListedSupertype.Legendary)
      its = case number voice of
        Oracle.Filter.Singular -> "its"
        Oracle.Filter.Plural -> "their"
      -- The words after a subject, which only the first need have.
      said v =
        [ Grammar.before (is v) being,
          Grammar.before (has v) having,
          Grammar.exactly (hasNot v <> "this ability") [CopyException.LoseThisAbility]
        ]
          <> fmap (\w -> Grammar.exactly (w <> "legendary") [CopyException.RemoveSupertypes legendary]) (isNot v)
          <> foldMap (\w -> [Grammar.before w called]) (name v)
      being =
        Grammar.choice
          [ described,
            Scope.rarely shorn,
            Grammar.exactly ("legendary in addition to " <> its <> " other types") [CopyException.AddSupertypes legendary],
            Scope.rarely (Grammar.exactly "legendary" [CopyException.AddSupertypes legendary]),
            Grammar.embed (\(p, t) -> [sized p t]) (\es -> case es of [CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness p t))] -> Just (p, t); _ -> Nothing) (Grammar.both (Grammar.after Number.amount "/") Number.amount),
            Grammar.partial (exceptions . pure) (\es -> case es of [CopyException.SetColors how cs] -> Just (Modification.Colors ColorScope.AsCharacteristic how cs); _ -> Nothing) (Becoming.coloring (number voice))
          ]
      described = through (Becoming.described quotation Count.amount (number voice))
      -- "It's a Food artifact and it loses all other card types" says that twice
      -- (CR 205.1a).
      shorn = Grammar.admitting (const (Foldable.any replacing)) (Grammar.choice (fmap (\(v, joint) -> Grammar.after described (joint <> loses v <> "all other card types")) [(voice, " and "), (unsaid (number voice), " and "), (voice, ", and ")]))
      replacing e = case e of
        CopyException.CardTypes ChangeMode.Replace _ -> True
        _ -> False
      having =
        Grammar.choice
          [ Grammar.exactly "this ability" [CopyException.GainThisAbility],
            Grammar.exactly "no mana cost" [CopyException.NoManaCost],
            through (Becoming.granted quotation),
            Grammar.partial (Just . (<> [CopyException.GainThisAbility])) (\es -> case List.unsnoc es of Just (front@(_ : _), CopyException.GainThisAbility) -> Just front; _ -> Nothing) (Grammar.after (through (Becoming.granted quotation)) " and this ability"),
            Grammar.partial (Just . (CopyException.GainThisAbility :)) (\es -> case es of CopyException.GainThisAbility : rest@(_ : _) -> Just rest; _ -> Nothing) (Grammar.before "this ability and " (through (Becoming.granted quotation)))
          ]
      called :: Grammar [Exception]
      called = Grammar.only (Grammar.embed CopyException.SetName (\e -> case e of CopyException.SetName n -> Just n; _ -> Nothing) (Grammar.choice [own, Noun.title]))
      own =
        Grammar.MkGrammar
          { Grammar.opens = Grammar.starting [Reference.self],
            Grammar.parse = \s t -> fmap (\((), after, rest) -> (CardName.MkCardName (Scope.title s), after, rest)) (Grammar.parse (Grammar.word Reference.self) s t),
            Grammar.render = \s n -> Monad.guard (CardName.unwrap n == Scope.title s) *> [(Text.pack Reference.self, s)]
          }
   in Grammar.choice (said voice <> fmap Scope.rarely (said (unsaid (number voice))))

sized :: Quantity.Quantity -> Quantity.Quantity -> Exception
sized p t = CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness p t))

-- | Exceptions as the changes that are said alike.
through :: Grammar [Modification] -> Grammar [Exception]
through g =
  Grammar.MkGrammar
    { Grammar.opens = Grammar.opens g,
      Grammar.parse = Grammar.parse (Grammar.partial exceptions (const Nothing) g),
      Grammar.render = \s es -> do
        ms <- alterations es
        Monad.guard (exceptions ms == Just es)
        Grammar.render g s ms
    }

-- | What changes to a permanent are as exceptions, the keywords of one together.
exceptions :: [Modification] -> Maybe [Exception]
exceptions ms =
  let one m = case m of
        Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just p) (Just t)) -> Just (sized p t)
        Modification.GainKeyword k -> Just (CopyException.GainKeywords (Set.singleton k))
        -- Granted by a copy effect, it defines them (CR 604.3a).
        Modification.GainAbility (GrantedAbility.Static a) | Just (Just p, Just t) <- Becoming.measured a -> Just (CopyException.SetPowerToughness (CopyPowerToughness.Defined (CharacteristicPT.MkCharacteristicPT p t)))
        Modification.GainAbility a -> Just (CopyException.GainAbility a)
        Modification.AddSupertype t -> Just (CopyException.AddSupertypes (Set.singleton t))
        Modification.CardType how t -> Just (CopyException.CardTypes how (Set.singleton t))
        Modification.Colors ColorScope.AsCharacteristic how cs -> Just (CopyException.SetColors how cs)
        _ -> do
          (how, t) <- subtype m
          Just (case how of ChangeMode.InAddition -> CopyException.AddSubtypes (Set.singleton t); ChangeMode.Replace -> CopyException.SetSubtypes (Set.singleton t))
      merged e es = case (e, es) of
        (CopyException.GainKeywords a, CopyException.GainKeywords b : rest) -> CopyException.GainKeywords (Set.union a b) : rest
        (CopyException.CardTypes h a, CopyException.CardTypes k b : rest) | h == k -> CopyException.CardTypes h (Set.union a b) : rest
        -- What follows the first of a set replaces with it.
        (CopyException.CardTypes ChangeMode.Replace a, CopyException.CardTypes ChangeMode.InAddition b : rest) -> CopyException.CardTypes ChangeMode.Replace (Set.union a b) : rest
        (CopyException.AddSubtypes a, CopyException.AddSubtypes b : rest) -> CopyException.AddSubtypes (Set.union a b) : rest
        (CopyException.SetSubtypes a, CopyException.AddSubtypes b : rest) -> CopyException.SetSubtypes (Set.union a b) : rest
        (CopyException.SetSubtypes a, CopyException.SetSubtypes b : rest) -> CopyException.SetSubtypes (Set.union a b) : rest
        _ -> e : es
   in fmap (List.sortOn rank . Foldable.foldr merged []) (traverse one ms)

subtype :: Modification -> Maybe (ChangeMode.ChangeMode, Subtype.Subtype)
subtype m = case m of
  Modification.CreatureSubtype how t -> Just (how, t)
  Modification.LandSubtype how t -> Just (how, t)
  Modification.Subtype how t -> Just (how, t)
  _ -> Nothing

-- | The order a description says things in: "a legendary 4/4 black Zombie
-- creature with flying".
rank :: CopyException.CopyException count ability -> Int
rank e = case e of
  CopyException.AddSupertypes _ -> 0
  CopyException.SetPowerToughness _ -> 1
  CopyException.SetColors _ _ -> 2
  CopyException.CardTypes _ _ -> 3
  CopyException.AddSubtypes _ -> 4
  CopyException.SetSubtypes _ -> 4
  _ -> 5

-- | The changes said as those exceptions are, in every order a set may be said.
alterations :: [Exception] -> [[Modification]]
alterations es =
  let -- Longer sets are said in the order they are held.
      orders xs = if Set.size xs > 4 then [Set.toList xs] else List.permutations (Set.toList xs)
      one e = case e of
        CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness p t)) -> [[Modification.SetBasePowerToughness (SetBasePowerToughness.MkSetBasePowerToughness (Just p) (Just t))]]
        CopyException.SetPowerToughness (CopyPowerToughness.Defined d) -> [[Modification.GainAbility (GrantedAbility.Static (Becoming.measuring (Just (CharacteristicPT.power d), Just (CharacteristicPT.toughness d))))]]
        CopyException.GainKeywords ks -> fmap (fmap Modification.GainKeyword) (orders ks)
        CopyException.GainAbility a -> [[Modification.GainAbility a]]
        CopyException.AddSupertypes ts -> [fmap Modification.AddSupertype (Set.toList ts)]
        CopyException.CardTypes how ts -> [fmap (uncurry Modification.CardType) (zip (how : repeat ChangeMode.InAddition) (List.sortOn (Noun.nounRank . Filter.HasCardType) (Set.toList ts)))]
        CopyException.SetColors how cs -> [[Modification.Colors ColorScope.AsCharacteristic how cs]]
        CopyException.AddSubtypes ts -> fmap (Becoming.subtyped True) (orders ts)
        CopyException.SetSubtypes ts -> fmap (Becoming.subtyped False) (orders ts)
        _ -> []
   in fmap Foldable.concat (traverse one es)

-- | What a permanent or a token is a copy of, one object.
original :: Grammar ObjectRef.ObjectRef
original =
  let -- A graveyard's card, exiled, is what it became. A permanent is copied as it
      -- last existed (CR 608.2h).
      buried s = Foldable.any (\slot -> fmap fst (Scope.interred s) == Just slot && (Maybe.isJust (Scope.exiled s) || Scope.adrift s == Just slot)) (Scope.antecedent s)
      pile f = EachCardInExiledPile.MkEachCardInExiledPile {EachCardInExiledPile.pile = ExiledPile.OwnAbilities, EachCardInExiledPile.filter = f, EachCardInExiledPile.top = False, EachCardInExiledPile.departed = False}
      one = ObjectRef.OneAmong CardSelection.ByChoice . ObjectRef.EachCardInExiledPile . pile . Just
      held = Grammar.embed one (\r -> case r of ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.EachCardInExiledPile p) | Just f <- EachCardInExiledPile.filter p, r == one f -> Just f; _ -> Nothing)
      graveyard = ZoneScope.Scoped . PlayerScope.Related
      hosted = ObjectRef.HostOfBound (HostOfBound.MkHostOfBound Target.selfSlot Nothing False)
   in Grammar.choice
        [ Reference.inSlot . Reference.lastKnown $
            Grammar.choice
              [ Reference.source,
                Grammar.admitting (\s _ -> buried s) (Reference.banished False ["it", "that card"]),
                Grammar.admitting (\s _ -> not (buried s)) (Grammar.choice [Reference.pronoun "it", Reference.that]),
                -- The spell cast, whatever has been targeted since.
                Grammar.admitting (\s _ -> Scope.befallen s == [Trigger.castSpell]) (Grammar.exactly "that spell" Trigger.castSpell),
                Scope.rarely (Reference.banished False ["the exiled card"]),
                Reference.targetPermanent Oracle.Filter.Singular,
                Reference.targetCardIn (graveyard PlayerRelation.You) Nothing " in your graveyard" Oracle.Filter.Singular,
                Reference.targetCardIn (graveyard PlayerRelation.AnyPlayer) Nothing " in a graveyard" Oracle.Filter.Singular
              ],
          -- As the permanent it is attached to last existed, too.
          Grammar.partial (const (Just hosted)) (\r -> Monad.guard (r == hosted) *> Just (ObjectRef.EachMatching Filter.IsHostOfSource)) Reference.hosting,
          -- What the source's own abilities exiled (CR 607.2a).
          Grammar.admitting (\s _ -> Maybe.isNothing (Scope.exiled s) && Maybe.isNothing (Scope.adrift s) && not (Scope.banishing s)) (Grammar.exactly "the exiled card" (ObjectRef.EachCardInExiledPile (pile Nothing))),
          Grammar.admitting (\s _ -> Scope.banishing s) (Grammar.exactly "the exiled card" (ObjectRef.InSlot Target.exiledSlot)),
          -- One of them, where there are two (CR 903.3).
          Grammar.exactly "your commander" (ObjectRef.OneAmong CardSelection.ByChoice (ObjectRef.EachCard Noun.commander)),
          held (Grammar.before "a " (Exiled.kinds Oracle.Filter.Singular)),
          held (Grammar.before "an " (Exiled.kinds Oracle.Filter.Singular)),
          Reference.inSlot (Reference.targetCardExiled Oracle.Filter.Singular)
        ]

-- | "~ becomes a copy of target creature until end of turn, except it has this
-- ability" (CR 707.4), its duration first or last.
becoming :: Grammar [Modification] -> Mood.Mood -> Grammar Effect
becoming quotation mood =
  let make (d, ((s, r), es)) = Effect.BecomeCopy BecomeCopy.MkBecomeCopy {BecomeCopy.original = CopyOriginal.OfObject r, BecomeCopy.subject = s, BecomeCopy.duration = Monad.guard (d /= Duration.Indefinite) *> Just d, BecomeCopy.exceptions = es, BecomeCopy.newTargets = False, BecomeCopy.exchange = False}
      match e = case e of
        Effect.BecomeCopy c | not (BecomeCopy.exchange c), CopyOriginal.OfObject r <- BecomeCopy.original c -> Just (Maybe.fromMaybe Duration.Indefinite (BecomeCopy.duration c), ((BecomeCopy.subject c, r), BecomeCopy.exceptions c))
        _ -> Nothing
      verbs n = case n of
        Oracle.Filter.Singular | mood /= Mood.Had -> [" becomes a copy of "]
        Oracle.Filter.Singular -> [" become a copy of "]
        Oracle.Filter.Plural -> [" become copies of "]
      forGood = Grammar.exactly "" Duration.Indefinite
      becomes n = named (Grammar.choice (fmap (\verb -> Grammar.both (Grammar.closed (unspoken (source (Reference.subject n))) verb) original) (verbs n)))
      -- "It" is the original's: "whenever a Dragon you control enters, you may
      -- have ~ become a copy of it".
      unspoken = leaving (\r before after -> if Foldable.notElem r [ObjectRef.EachMatching Filter.IsSource, ObjectRef.InSlot Target.selfSlot] then after else before {Scope.slots = Scope.slots after, Scope.supply = Scope.supply after, Scope.targeted = Scope.targeted after, Scope.bearer = Scope.bearer after, Scope.titles = Scope.titles after, Scope.unread = Scope.unread after})
      -- After it, "it" is the copy.
      named = leaving $ \(s, _) _ after -> case s of
        ObjectRef.InSlot slot -> after {Scope.antecedent = [slot], Scope.gathered = Nothing, Scope.plural = False}
        _ -> after
      -- The source is one object, however card data says so.
      source g = g {Grammar.render = \s r -> Grammar.render g s (if r == ObjectRef.EachMatching Filter.IsSource then ObjectRef.InSlot Target.selfSlot else r)}
      except = excepting quotation (pronouns <> nouns "that creature" "those creatures")
      last_ n = Grammar.partial (\((x, d), es) -> Just (d, (x, es))) (\(d, (x, es)) -> Just ((x, d), es)) (Grammar.both (Grammar.both (becomes n) (Grammar.choice [Time.trailing, forGood])) except)
      first n = Grammar.both Time.leading (Grammar.both (becomes n) except)
      whole n = last_ n : (Monad.guard (mood == Mood.Stated) *> [first n])
   in Grammar.whereSaid [" copy of ", " copies of "] (Grammar.embed make match (Grammar.choice (Foldable.concatMap whole [Oracle.Filter.Singular, Oracle.Filter.Plural])))

-- | "A token that's a copy of target artifact, except it has haste", "two tapped
-- tokens that are copies of ~" (CR 707.2).
duplicate :: Grammar [Modification] -> PlayerRef.PlayerRef -> Grammar Effect
duplicate quotation who =
  let make ((n, (tapped, attacking)), (r, es)) =
        Effect.CreateCopy
          CreateCopy.MkCreateCopy
            { CreateCopy.quantity = n,
              CreateCopy.original = CopyOriginal.OfObject r,
              CreateCopy.riders = EntryRiders.defaultValue {EntryRiders.tapped = tapped, EntryRiders.attacking = attacking},
              CreateCopy.slot = Nothing,
              CreateCopy.exceptions = es,
              CreateCopy.creator = who,
              CreateCopy.linked = False,
              CreateCopy.linkExiled = Nothing,
              CreateCopy.zone = Zone.Battlefield
            }
      match e = case e of
        Effect.CreateCopy c | CreateCopy.zone c == Zone.Battlefield, CopyOriginal.OfObject r <- CreateCopy.original c -> Just ((CreateCopy.quantity c, (EntryRiders.tapped (CreateCopy.riders c), EntryRiders.attacking (CreateCopy.riders c))), (r, CreateCopy.exceptions c))
        _ -> Nothing
      one = Quantity.Literal 1
      states = [("", (TapState.Untapped, Nothing)), ("tapped ", (TapState.Tapped, Nothing)), ("tapped and attacking ", (TapState.Tapped, Just EntryAttack.Chosen))]
      state = Grammar.choice (fmap (uncurry Grammar.exactly) states)
      single = Grammar.both (Grammar.exactly "a " one) (Grammar.after state "token that's a copy of ")
      several = Grammar.both (Grammar.admitting (const (/= one)) Number.manifold) (Grammar.before " " (Grammar.after state "tokens that are copies of "))
      minted n g = Grammar.both g (Grammar.both original (Reference.supposing token (excepting quotation (List.sortOn ((/= n) . number) (pronouns <> nouns "the token" "the tokens")))))
      token s = s {Scope.bearer = Set.insert Filter.IsToken (Scope.bearer s)}
      -- How it enters, said in a sentence of its own (CR 508.4).
      entering =
        let plain = (TapState.Untapped, Nothing)
            assailing = (TapState.Tapped, Just EntryAttack.Chosen)
            turned from to ((n, how), rest) = Monad.guard (how == from) *> Just ((n, to), rest)
         in Scope.rarely (Grammar.partial (turned plain assailing) (turned assailing plain) (Grammar.closed (minted Oracle.Filter.Singular single) ". the token enters tapped and attacking"))
   in Grammar.admitting (\s _ -> not (Scope.tokened s)) . linking $ Grammar.embed make match (Grammar.choice [minted Oracle.Filter.Singular single, minted Oracle.Filter.Plural several, entering])

-- | "A Tarmogoyf token", a copy of the card of that name (CR 707.13).
entitled :: PlayerRef.PlayerRef -> Grammar Effect
entitled who =
  let make called = Effect.CreateCopy CreateCopy.MkCreateCopy {CreateCopy.quantity = Quantity.Literal 1, CreateCopy.original = CopyOriginal.Named called, CreateCopy.riders = EntryRiders.defaultValue, CreateCopy.slot = Nothing, CreateCopy.exceptions = [], CreateCopy.creator = who, CreateCopy.linked = False, CreateCopy.linkExiled = Nothing, CreateCopy.zone = Zone.Battlefield}
      names = fmap Text.pack ["Mana Crypt", "Tarmogoyf"]
   in Grammar.embed make (\e -> case e of Effect.CreateCopy c | CopyOriginal.Named called <- CreateCopy.original c -> Just called; _ -> Nothing) (Grammar.before "a " (Grammar.after (Grammar.spelled (fmap (\title -> (title, CardName.MkCardName title)) names)) " token"))

-- | A copy given an ability that speaks of "the exiled card", which is the one
-- exiled just before the copy was created (CR 607.1d).
linking :: Grammar Effect -> Grammar Effect
linking g =
  let speaks e = case e of
        Effect.CreateCopy c -> Foldable.any (\x -> case x of CopyException.GainAbility (GrantedAbility.Triggered t) -> Foldable.any ofCreator (acts t); _ -> False) (CreateCopy.exceptions c)
        _ -> False
      acts = foldMap (foldMap (Foldable.toList . Clause.effects) . Mode.clauses) . Modal.modes . TriggeredAbility.modal
      ofCreator e = case e of
        Effect.MoveToZone m | ObjectRef.EachCardInExiledPile p <- MoveToZone.ref m -> EachCardInExiledPile.pile p == ExiledPile.OfCreator
        _ -> False
      link slot e = case e of
        Effect.CreateCopy c -> Effect.CreateCopy c {CreateCopy.linkExiled = slot}
        _ -> e
      linkOf e = case e of
        Effect.CreateCopy c -> CreateCopy.linkExiled c
        _ -> Nothing
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.opens g,
          Grammar.parse = \s t -> do
            (e, after, rest) <- Grammar.parse g s t
            if speaks e
              then foldMap (\(slot, _) -> pure (link (Just slot) e, Reference.reading slot after, rest)) (Scope.exiled s)
              else pure (e, after, rest),
          Grammar.render = \s e -> case linkOf e of
            Just slot -> Monad.guard (speaks e && fmap fst (Scope.exiled s) == Just slot) *> fmap (fmap (Reference.reading slot)) (Grammar.render g s (link Nothing e))
            Nothing -> Monad.guard (not (speaks e)) *> Grammar.render g s e
        }

-- | "For each creature you control, create a token that's a copy of that
-- creature": a copy of every one of them.
mirrored :: Grammar [Modification] -> PlayerRef.PlayerRef -> Grammar Effect
mirrored quotation who =
  let each = SlotName.MkSlotName (Text.pack "each")
      turned from to e = case e of
        Effect.CreateCopy c | CreateCopy.original c == CopyOriginal.OfObject from -> Just (Effect.CreateCopy c {CreateCopy.original = CopyOriginal.OfObject to})
        _ -> Nothing
      whole fs = ObjectRef.EachMatching (Noun.conjunction fs)
      inside fs s = (Reference.bearing fs s) {Scope.antecedent = [each], Scope.befallen = [], Scope.called = Noun.callings (Noun.conjunction fs) <> [Text.pack "permanent"], Scope.gathered = Nothing, Scope.plural = False}
      -- Phrased as an instruction on each of them, whose target it may announce.
      phrase :: Grammar [Noun.Conjunct]
      phrase =
        Grammar.partial
          (\r -> case r of ObjectRef.EachMatching f -> Just (Noun.conjuncts f); _ -> Nothing)
          (Just . whole)
          (Grammar.before "for " (Grammar.after (Reference.every "each " Oracle.Filter.Singular) ", create "))
      one = duplicate quotation who
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["for each "],
          Grammar.parse = \s t -> do
            (fs, s1, t1) <- Grammar.parse phrase s t
            (e, after, rest) <- Grammar.parse one (inside fs s1) t1
            whole_ <- foldMap pure (turned (ObjectRef.InSlot each) (whole fs) e)
            pure (whole_, after {Scope.antecedent = Scope.antecedent s}, rest),
          Grammar.render = \s e -> do
            fs <- case e of
              Effect.CreateCopy c | CopyOriginal.OfObject (ObjectRef.EachMatching f) <- CreateCopy.original c -> [Noun.conjuncts f]
              _ -> []
            inner <- foldMap pure (turned (whole fs) (ObjectRef.InSlot each) e)
            (t1, s1) <- Grammar.render phrase s fs
            (t2, after) <- Grammar.render one (inside fs s1) inner
            [(t1 <> t2, after {Scope.antecedent = Scope.antecedent s})]
        }

-- | "Create a token that's a copy of a nonlegendary enchantment you control",
-- the one picked as this happens (CR 608.2d).
duplicatePicked :: Grammar [Effect]
duplicatePicked =
  let slot = SlotName.MkSlotName (Text.pack "chosen")
      made = Effect.CreateCopy CreateCopy.MkCreateCopy {CreateCopy.quantity = Quantity.Literal 1, CreateCopy.original = CopyOriginal.OfObject (ObjectRef.InSlot slot), CreateCopy.exceptions = [], CreateCopy.riders = EntryRiders.defaultValue, CreateCopy.slot = Nothing, CreateCopy.creator = Reference.you, CreateCopy.linked = False, CreateCopy.linkExiled = Nothing, CreateCopy.zone = Zone.Battlefield}
      choosing c = Effect.ChoosePermanents ChoosePermanents.MkChoosePermanents {ChoosePermanents.permanents = c, ChoosePermanents.slot = slot, ChoosePermanents.pileChooser = Nothing, ChoosePermanents.rest = Nothing, ChoosePermanents.linked = False, ChoosePermanents.act = Nothing, ChoosePermanents.secret = False}
      make f = [choosing (Picking.pick HowMany.one f), made]
   in Reference.forgetting $
        Grammar.embed
          make
          (\es -> case es of Effect.ChoosePermanents p : _ -> Just (ChosenPermanents.filter (ChoosePermanents.permanents p)); _ -> Nothing)
          (Grammar.before "create a token that's a copy of " (Grammar.admitting (const (Foldable.any Noun.isHeld . Noun.conjuncts)) (Cost.articled Noun.Permanent)))

-- | "Create a token that's a copy of a random creature card with mana value X",
-- a card of the reference (CR 108.1).
duplicateRandom :: Grammar Effect
duplicateRandom =
  let made from = Effect.CreateCopy CreateCopy.MkCreateCopy {CreateCopy.quantity = Quantity.Literal 1, CreateCopy.original = CopyOriginal.AtRandom CopyPart.Whole from, CreateCopy.exceptions = [], CreateCopy.riders = EntryRiders.defaultValue, CreateCopy.slot = Nothing, CreateCopy.creator = Reference.you, CreateCopy.linked = False, CreateCopy.linkExiled = Nothing, CreateCopy.zone = Zone.Battlefield}
      picked =
        Grammar.partial
          (\(_, (cards, _)) -> case cards of ConjureCards.Reference r -> Just r; _ -> Nothing)
          (\r -> Just (Quantity.Literal 1, (ConjureCards.Reference r, CardSelection.AtRandom)))
          Conjuring.picked
   in Grammar.embed
        made
        (\e -> case e of Effect.CreateCopy c | CopyOriginal.AtRandom CopyPart.Whole from <- CreateCopy.original c -> Just from; _ -> Nothing)
        (Grammar.before "create a token that's a copy of " picked)

-- | "Copy that spell twice. You may choose new targets for the copies" (CR
-- 707.10), "copy it, except the copy isn't legendary", or what another player may
-- do: "copy ~ and may choose a new target for that copy".
spell :: Grammar [Modification] -> PlayerRef.PlayerRef -> Grammar Effect
spell quotation who =
  let make ((r, n), (es, how)) = Effect.CopyStackObject CopyStackObject.MkCopyStackObject {CopyStackObject.ref = r, CopyStackObject.targets = how, CopyStackObject.quantity = n, CopyStackObject.copier = who, CopyStackObject.exceptions = es, CopyStackObject.slot = Nothing, CopyStackObject.carrier = Nothing, CopyStackObject.chapter = Nothing}
      match e = case e of
        Effect.CopyStackObject c -> Just ((CopyStackObject.ref c, CopyStackObject.quantity c), (CopyStackObject.exceptions c, CopyStackObject.targets c))
        _ -> Nothing
      onStack =
        Grammar.choice
          [ Reference.inSlot (Grammar.choice [Reference.targetSpell, Grammar.admitting (const (/= Target.selfSlot)) (Reference.pronoun "it"), Reference.thatSpell, Retargeting.targetAbility, Retargeting.targetEither Retargeting.aims, Reference.thatCalled (const [Text.pack "ability"])]),
            -- A spell copying itself.
            Grammar.partial (\slot -> Monad.guard (slot == Target.selfSlot) *> Just itself) (\r -> Monad.guard (r == itself) *> Just Target.selfSlot) (Reference.again Reference.source (Reference.pronoun "it"))
          ]
      itself = ObjectRef.EachOnStack Filter.IsSource
      times = Grammar.choice [Grammar.exactly "" CopyStackObject.defaultQuantity, Grammar.exactly " twice" (Quantity.Literal 2), Grammar.after (Grammar.before " " (Grammar.admitting (const (\n -> Foldable.notElem n [Quantity.Literal 1, Quantity.Literal 2])) Number.manifold)) " times", Grammar.before " for each " (Grammar.choice [preceding, Count.counting Oracle.Filter.Singular])]
      preceding =
        Grammar.embed
          (\(n, slot) -> Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Count n)))
          (\q -> case q of Quantity.AgainstSlot (AgainstSlot.MkAgainstSlot slot (Quantity.Count n)) -> Just (n, slot); _ -> Nothing)
          Record.earlier
      except = excepting quotation (nouns "the copy" "the copies" <> pronouns)
      yours = who == CopyStackObject.defaultCopier
      choosing =
        Grammar.choice
          ( Grammar.exactly "" CopyTargets.Copied
              : do
                (joint, rare) <- if yours then [(". you may", False), (" and you may", True), (", and you may", True), (" and may", True)] else [(" and may", False)]
                (targets, unusual) <- [(" choose new targets for ", False), (" choose a new target for ", True)]
                (copies, distant) <- [("the copy", False), ("the copies", False), ("that copy", True)]
                [(if rare || unusual || distant then Scope.rarely else id) (Grammar.exactly (joint <> targets <> copies) CopyTargets.ChosenByController)]
          )
      -- CR 707.10d: a copy for each, of what is said to have one target.
      fanned :: Grammar Effect
      fanned =
        let creature = Filter.HasCardType CardType.Creature
            others = Filter.Not Filter.IsSource
            each f = CopyTargets.ForEach (ObjectRef.EachMatching (Noun.conjunction (Noun.conjuncts f <> [others])))
            ending noun = Grammar.choice (fmap (\w -> Grammar.word (" " <> w <> " " <> noun <> " could target. each copy targets a different one of those creatures")) ["that", "that the"])
            described = Grammar.admitting (const (Foldable.elem creature . Noun.conjuncts)) (Noun.filtered (Noun.phrase Noun.Permanent Oracle.Filter.Singular))
            one noun slot =
              Grammar.partial
                (\(r, (f, ())) -> Just (make ((ObjectRef.InSlot r, CopyStackObject.defaultQuantity), ([], each f))))
                ( \e -> case match e of
                    Just ((ObjectRef.InSlot r, _), (_, CopyTargets.ForEach (ObjectRef.EachMatching f)))
                      | let g = Noun.conjunction (List.delete others (Noun.conjuncts f)),
                        e == make ((ObjectRef.InSlot r, CopyStackObject.defaultQuantity), ([], each g)) ->
                          Just (r, (g, ()))
                    _ -> Nothing
                )
                (Grammar.both slot (Grammar.before " for each other " (Grammar.both described (ending noun))))
         in Grammar.mentioning " could target" (Grammar.before "copy " (Grammar.choice [one "spell" Reference.thatSpell, one "ability" (Reference.thatCalled (const [Text.pack "ability"])), one "ability" Reference.asWorded]))
   in Grammar.choice [Grammar.embed make match (Grammar.before "copy " (Grammar.both (Grammar.both onStack times) (Grammar.both except choosing))), Grammar.admitting (const (const yours)) fanned]

-- | "Copy target spell. If c, copy that spell twice instead. You may choose new
-- targets for the copies" (CR 707.10c), said of every copy the clauses make.
retargeted :: Grammar [Clause.Clause Card.Card Ability] -> Grammar [Clause.Clause Card.Card Ability]
retargeted g =
  let turning from to = traverse (\c -> fmap (\es -> c {Clause.effects = es}) (traverse (turn from to) (Clause.effects c)))
      turn from to e = case e of
        Effect.CopyStackObject c -> Monad.guard (CopyStackObject.targets c == from) *> Just (Effect.CopyStackObject c {CopyStackObject.targets = to})
        -- A copy made later is no copy yet.
        Effect.ArmDelayedTrigger _ -> Nothing
        _ -> Just e
      copies cs = Foldable.any (Foldable.any isCopy . Clause.effects) (cs :: [Clause.Clause Card.Card Ability])
      isCopy e = case e of
        Effect.CopyStackObject _ -> True
        _ -> False
      closing = Grammar.choice (fmap (\w -> Grammar.word (". you may choose new targets for " <> w)) ["the copy", "the copies"])
   in Grammar.mentioning ". you may choose new targets for the cop" $
        Grammar.partial
          (\(cs, ()) -> Monad.guard (copies cs) *> turning CopyTargets.Copied CopyTargets.ChosenByController cs)
          (\cs -> Monad.guard (copies cs) *> fmap (\ds -> (ds, ())) (turning CopyTargets.ChosenByController CopyTargets.Copied cs))
          (Grammar.both g closing)

-- | A clause that copies and then does something more, so that new targets are
-- said after both.
unfinished :: Grammar (Clause.Clause Card.Card Ability) -> Grammar (Clause.Clause Card.Card Ability)
unfinished = Grammar.admitting . const $ \c -> case reverse (Foldable.toList (Clause.effects c)) of
  Effect.CopyStackObject _ : _ -> False
  _ -> True

-- | "Copy that spell or ability", of whichever of the two the event was: the
-- other is none to copy.
whichever :: Grammar [Effect]
whichever =
  let copy how slot = Effect.CopyStackObject CopyStackObject.MkCopyStackObject {CopyStackObject.ref = ObjectRef.InSlot slot, CopyStackObject.targets = how, CopyStackObject.quantity = CopyStackObject.defaultQuantity, CopyStackObject.copier = CopyStackObject.defaultCopier, CopyStackObject.exceptions = [], CopyStackObject.slot = Nothing, CopyStackObject.carrier = Nothing, CopyStackObject.chapter = Nothing}
      both_ how = fmap (copy how) [Trigger.castSpell, Trigger.thatAbility]
   in Grammar.admitting (\s _ -> Scope.joint s == [Trigger.castSpell, Trigger.thatAbility]) . Grammar.before "copy that spell or ability" $
        Grammar.choice [Grammar.exactly "" (both_ CopyTargets.Copied), Grammar.exactly ". you may choose new targets for the copy" (both_ CopyTargets.ChosenByController)]

-- | "As a copy of ~", which others enter as with no choice (CR 614.1d).
alike :: AsCopy.AsCopy Ability Effect
alike =
  AsCopy.MkAsCopy
    { AsCopy.eligible = Filter.IsSource,
      AsCopy.count = Quantity.Literal 1,
      AsCopy.amount = Nothing,
      AsCopy.clauses = [],
      AsCopy.tapped = False,
      AsCopy.whenYouDo = Seq.empty,
      AsCopy.among = CopyDomain.InZone Zone.Battlefield,
      AsCopy.duration = Nothing,
      AsCopy.recipient = CopyRecipient.ThisObject,
      AsCopy.optional = False
    }

-- | "You may have ~ enter tapped as a copy of any creature on the battlefield,
-- except it has haste" (CR 707.5).
entry :: Grammar [Modification] -> Grammar (AsCopy.AsCopy Ability Effect)
entry quotation =
  let make (tapped, (((f, among), es), then_)) = do
        plain <- traverse (counting literal) es
        Just
          AsCopy.MkAsCopy
            { AsCopy.eligible = f,
              AsCopy.count = Quantity.Literal 1,
              AsCopy.amount = Nothing,
              AsCopy.clauses = Monad.guard (not (Foldable.null plain)) *> [CopyClause.MkCopyClause {CopyClause.condition = Nothing, CopyClause.exceptions = plain, CopyClause.counters = Nothing, CopyClause.copiedCounters = False}],
              AsCopy.tapped = tapped,
              AsCopy.whenYouDo = Seq.fromList then_,
              AsCopy.among = CopyDomain.InZone among,
              AsCopy.duration = Nothing,
              AsCopy.recipient = CopyRecipient.ThisObject,
              AsCopy.optional = True
            }
      match c = case AsCopy.among c of
        CopyDomain.InZone among -> do
          es <- traverse (counting (Just . Quantity.Literal)) (Foldable.concatMap CopyClause.exceptions (AsCopy.clauses c))
          let parts = (AsCopy.tapped c, (((AsCopy.eligible c, among), es), Foldable.toList (AsCopy.whenYouDo c)))
          Monad.guard (make parts == Just c) *> Just parts
        _ -> Nothing
      literal q = case q of
        Quantity.Literal n -> Just n
        _ -> Nothing
      being = Reference.noting (\(f, _) -> Reference.bearing (Noun.conjuncts f))
      in_ zone = Grammar.embed (\f -> (f, zone)) (\(f, z) -> Monad.guard (z == zone) *> Just f)
      phrase kind = Noun.filtered (Noun.phrase kind Oracle.Filter.Singular)
      held = Grammar.admitting (const (Foldable.any Noun.isHeld . Noun.conjuncts))
      eligible =
        Grammar.choice
          [ in_ Zone.Battlefield (Grammar.before "any " (Grammar.after (phrase Noun.Permanent) " on the battlefield")),
            in_ Zone.Battlefield (held (Cost.articled Noun.Permanent)),
            Scope.rarely (in_ Zone.Battlefield (Grammar.after (Cost.articled Noun.Permanent) " on the battlefield")),
            in_ Zone.Battlefield (Grammar.before "any " (Grammar.admitting (const (Foldable.any arrived . Noun.conjuncts)) (phrase Noun.Permanent))),
            in_ Zone.Graveyard (Grammar.before "any " (Grammar.after (phrase Noun.Card) " in a graveyard")),
            in_ Zone.Graveyard (Grammar.before "any " (buried [] " in a graveyard")),
            in_ Zone.Graveyard (Grammar.before "any " (buried [Filter.HeldBy Holder.Owner (ControllerRelation.Related PlayerRelation.You)] " in your graveyard")),
            Scope.rarely (in_ Zone.Graveyard (Grammar.after (Cost.articled Noun.Card) " in a graveyard"))
          ]
      -- CR 707.9g.
      banished = Effect.MoveToZone MoveToZone.MkMoveToZone {MoveToZone.ref = ObjectRef.InSlot (SlotName.MkSlotName (Text.pack "thatCopiedObject")), MoveToZone.zone = Zone.Exile, MoveToZone.riders = EntryRiders.defaultValue, MoveToZone.slot = Nothing, MoveToZone.origin = Nothing, MoveToZone.placement = LibraryPlacement.defaultValue, MoveToZone.duration = Nothing, MoveToZone.piling = Piling.Unpiled}
      arrived f = case f of
        Filter.EnteredThisTurn _ -> True
        _ -> False
      -- "Creature card in your graveyard that was put there from the battlefield
      -- this turn", given what else says whose it is.
      buried whose place =
        Grammar.partial
          (\(f, since) -> since *> fmap (Noun.conjunction . (<> whose)) (Noun.arriving (Noun.conjuncts f) since))
          (\f -> let fs = Noun.conjuncts f in Monad.guard (Foldable.all (\g -> Foldable.elem g fs) whose) *> Noun.arrived (filter (\g -> Foldable.notElem g whose) fs) >>= \(gs, since) -> since *> Just (Noun.conjunction gs, since))
          (Grammar.both (Grammar.after (phrase Noun.Card) place) (Noun.putThere Oracle.Filter.Singular))
      how = Grammar.choice [Grammar.exactly "enter as a copy of " False, Grammar.exactly "enter tapped as a copy of " True]
   in Grammar.partial make match (Grammar.before ("you may have " <> Reference.self <> " ") (Grammar.both how (Grammar.both (Grammar.both (being eligible) (excepting quotation pronouns)) (Grammar.choice [Grammar.exactly "" [], Grammar.exactly ". when you do, exile that card" [banished]]))))

-- | An exception with its numbers counted otherwise, of those these words have.
counting :: (a -> Maybe b) -> CopyException.CopyException a ability -> Maybe (CopyException.CopyException b ability)
counting count e = case e of
  CopyException.SetPowerToughness (CopyPowerToughness.Numbers (SetPowerToughness.MkSetPowerToughness p t)) -> fmap (CopyException.SetPowerToughness . CopyPowerToughness.Numbers) (SetPowerToughness.MkSetPowerToughness <$> count p <*> count t)
  CopyException.GainKeywords ks -> Just (CopyException.GainKeywords ks)
  CopyException.GainThisAbility -> Just CopyException.GainThisAbility
  CopyException.LoseThisAbility -> Just CopyException.LoseThisAbility
  CopyException.CardTypes how ts -> Just (CopyException.CardTypes how ts)
  CopyException.AddSubtypes ts -> Just (CopyException.AddSubtypes ts)
  CopyException.AddSupertypes ts -> Just (CopyException.AddSupertypes ts)
  CopyException.SetSubtypes ts -> Just (CopyException.SetSubtypes ts)
  CopyException.RemoveSupertypes ts -> Just (CopyException.RemoveSupertypes ts)
  CopyException.SetName n -> Just (CopyException.SetName n)
  CopyException.SetColors how cs -> Just (CopyException.SetColors how cs)
  CopyException.ChooseColors how -> Just (CopyException.ChooseColors how)
  CopyException.SetInitial letter -> Just (CopyException.SetInitial letter)
  CopyException.GainKeywordAtManaCost k -> Just (CopyException.GainKeywordAtManaCost k)
  CopyException.NoManaCost -> Just CopyException.NoManaCost
  CopyException.GainAbility a -> Just (CopyException.GainAbility a)
  _ -> Nothing
