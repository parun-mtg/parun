{-# LANGUAGE Safe #-}

-- Abilities in quotation marks, which one object gives another or a token is
-- created with (CR 113.3): "Enchanted creature has \"{T}: Add {G}.\"". What such an
-- ability does may quote another, so how instructions are read is a parameter,
-- which 'Parun.Oracle.Syntax.Effect' gives.
module Parun.Oracle.Syntax.Quotation where

import qualified Control.Monad as Monad
import qualified Data.Char as Char
import qualified Data.Foldable as Foldable
import Data.List.NonEmpty (NonEmpty ((:|)))
import qualified Data.Maybe as Maybe
import qualified Data.Sequence as Seq
import qualified Data.Set as Set
import qualified Data.Text as Text
import qualified Parun.Extra.Text as Text.Extra
import qualified Parun.Oracle.Filter as Oracle.Filter
import qualified Parun.Oracle.Syntax.Attempt as Attempt
import qualified Parun.Oracle.Syntax.Becoming as Becoming
import qualified Parun.Oracle.Syntax.Befalling as Befalling
import qualified Parun.Oracle.Syntax.Casting as Casting
import qualified Parun.Oracle.Syntax.Comparing as Comparing
import qualified Parun.Oracle.Syntax.Condition as Condition
import qualified Parun.Oracle.Syntax.Cost as Cost
import qualified Parun.Oracle.Syntax.Count as Count
import qualified Parun.Oracle.Syntax.Damage as Damage
import qualified Parun.Oracle.Syntax.Grammar as Grammar
import qualified Parun.Oracle.Syntax.Keyword as Syntax.Keyword
import qualified Parun.Oracle.Syntax.Lending as Lending
import qualified Parun.Oracle.Syntax.Melding as Melding
import qualified Parun.Oracle.Syntax.Pricing as Pricing
import qualified Parun.Oracle.Syntax.Reference as Reference
import qualified Parun.Oracle.Syntax.Replacement as Replacement
import qualified Parun.Oracle.Syntax.Scope as Scope
import qualified Parun.Oracle.Syntax.Static as Static
import qualified Parun.Oracle.Syntax.Trigger as Trigger
import qualified Parun.Oracle.Target as Target
import qualified Parun.Types.AbilityName as AbilityName
import qualified Parun.Types.ActivatedAbility as ActivatedAbility
import qualified Parun.Types.ActivationRestriction as ActivationRestriction
import qualified Parun.Types.Activator as Activator
import qualified Parun.Types.BeginningStep as BeginningStep
import qualified Parun.Types.Card as Card
import qualified Parun.Types.CardType as CardType
import qualified Parun.Types.CastObligation as CastObligation
import qualified Parun.Types.Clause as Clause
import qualified Parun.Types.ClauseIndex as ClauseIndex
import qualified Parun.Types.CombatStep as CombatStep
import qualified Parun.Types.Copyability as Copyability
import qualified Parun.Types.Cost as Cost.Type
import qualified Parun.Types.DefinedX as DefinedX
import qualified Parun.Types.DuringPhase as DuringPhase
import qualified Parun.Types.Effect as Effect
import qualified Parun.Types.EndingStep as EndingStep
import qualified Parun.Types.Filter as Filter
import qualified Parun.Types.GrantedAbility as GrantedAbility
import qualified Parun.Types.InterveningCheck as InterveningCheck
import qualified Parun.Types.Keyword as Keyword
import qualified Parun.Types.ListedSubtype as ListedSubtype
import qualified Parun.Types.ManaCost as ManaCost
import qualified Parun.Types.ManaSymbol as ManaSymbol
import qualified Parun.Types.Modal as Modal
import qualified Parun.Types.Mode as Mode
import qualified Parun.Types.Modification as Modification
import qualified Parun.Types.ModifyTarget as ModifyTarget
import qualified Parun.Types.ObjectRef as ObjectRef
import qualified Parun.Types.OfferCast as OfferCast
import qualified Parun.Types.Optionality as Optionality
import qualified Parun.Types.Phase as Phase
import qualified Parun.Types.PhaseSelector as PhaseSelector
import qualified Parun.Types.PlayerRef as PlayerRef
import qualified Parun.Types.PlayerRelation as PlayerRelation
import qualified Parun.Types.SlotName as SlotName
import qualified Parun.Types.SpentOn as SpentOn
import qualified Parun.Types.StepBegins as StepBegins
import qualified Parun.Types.Subtype as Subtype
import qualified Parun.Types.TriggerCondition as TriggerCondition
import qualified Parun.Types.TriggerLimit as TriggerLimit
import qualified Parun.Types.TriggeredAbility as TriggeredAbility
import qualified Parun.Types.TurnScope as TurnScope
import qualified Parun.Types.Zone as Zone

type Grammar = Reference.Grammar

type Ability = Static.Ability

type Modification = Static.Modification

type Payload = Modal.Modal Card.Card Ability

-- | A quoted ability as what its holder gains, given how instructions are read,
-- those of an activated ability first. Nothing in it is of what is outside it, and
-- the other way about. A period or comma closing it is the sentence's as much as
-- its own, so it is left for what comes after the quotation.
quotation :: Grammar Payload -> Grammar Payload -> Grammar [Modification]
quotation costed payload =
  let g = quotable costed payload
      -- Of what it costs, it is the spell cast.
      casts m = case m of
        Modification.GainAbility (GrantedAbility.SelfCostReduction _) -> True
        Modification.GainAbility (GrantedAbility.SelfAlternativeCost _) -> True
        _ -> False
      triggers m = case m of
        Modification.GainAbility (GrantedAbility.Triggered _) -> True
        _ -> False
      stop = Text.pack "."
      inner = Text.pack "'"
      markIn s = if Scope.quoted s then inner else Text.pack "\""
      -- What closes a quotation inside this one closes this one too.
      closed body = case Text.unsnoc body of
        Just (said, c) | Foldable.elem c (".," :: String) -> (said, Text.singleton c)
        Just (said, '\'') | Just more <- Text.stripSuffix stop said -> (more <> inner, stop)
        _ -> (body, Text.empty)
      -- A way to word it, and that of the text wanted alone if it is one: the
      -- words around it are tried with each.
      worded s a =
        let ways within_ = do
              (t, after) <- Grammar.render g within_ a
              -- An X no words say the value of.
              Monad.guard (Maybe.isNothing (Scope.defined after))
              foldMap pure (Text.stripSuffix stop t)
            -- Those that are a quotation of the text.
            quoting text = do
              each <- marked s (Text.toLower text)
              let (body, _) = closed each
              take 1 . filter ((== body) . Reference.unnamed . Text.toLower) $ ways (within s) {Scope.wanted = body <$ Scope.wanted s, Scope.aimed = body <$ Scope.aimed s}
         in case (Scope.aimed s, foldMap quoting (Scope.wanted s)) of
              (Just text, _) -> quoting text
              (Nothing, body : _) -> [body]
              -- A trigger within another quotation is worded once, each of its many
              -- wordings otherwise being tried with all those around it.
              _ | Scope.quoted s && Maybe.isNothing (Scope.wanted s) && Foldable.any triggers a -> take 1 (ways (within s))
              _ -> ways (within s)
      -- What is between marks: those of an inner quotation open after a space, and
      -- close as `ends` says.
      marked s text
        | Scope.quoted s = Text.Extra.breakOnAll (' ' :| "'") text >>= fmap fst . ends s . Text.drop 2 . snd
        | otherwise = quoted_ (Text.splitOn (markIn s) text)
      quoted_ pieces = case pieces of
        _ : inside : rest -> inside : quoted_ rest
        _ -> []
      -- An apostrophe is no closing mark: a letter follows it.
      ends s t = filter (maybe True (not . Char.isAlphaNum . fst) . Text.uncons . Text.drop 1 . snd) (if Scope.quoted s then Text.Extra.breakOnAll ('\'' :| "") t else [Text.Extra.breakOn (markIn s) t])
   in Grammar.MkGrammar
        { Grammar.opens = Grammar.starting ["\"", "'"],
          Grammar.parse = \s t -> do
            quoted <- Attempt.strip (markIn s) t
            (body, end) <- Attempt.each (ends s quoted)
            let (said, punctuation) = closed body
                tried = do
                  (a, _, rest) <- Grammar.parse g (within s) (said <> stop)
                  Attempt.at rest (Monad.guard (Text.null rest) *> [a])
                -- How far it was followed, as of the text around it.
                followed n = Text.length quoted - min (Text.length body) (Text.length said + 1 - n)
            Monad.guard (not (Text.null end))
            -- "The exiled card", where the words around it exiled something, is
            -- that and not one of the source's own abilities' (CR 607.2a). A
            -- token's is seen to where it is created
            -- ('Parun.Oracle.Syntax.Copying.linking').
            let mentioned = Text.isInfixOf (Text.pack "the exiled card") said
            Monad.guard (not mentioned || Set.member Filter.IsToken (Scope.bearer s) || not (exiling s) || Maybe.isJust (outcast s))
            a <- Attempt.measured followed tried
            pure (a, if mentioned then spoken s else s, punctuation <> Text.drop 1 end),
          Grammar.render = \s a -> do
            body <- worded s a
            let mark = markIn s
            -- A third quotation has no marks left.
            Monad.guard (not (Text.isInfixOf mark body) || Scope.quoted s && not (Text.isInfixOf (Text.pack " '") body))
            pure (mark <> Text.replace (Text.pack Reference.self) (if Foldable.any casts a then Text.pack "this spell" else holder s) body <> mark, if Text.isInfixOf (Text.pack "the exiled card") (Text.toLower body) then spoken s else s)
        }

-- | Whether the words so far exiled anything.
exiling :: Scope.Scope -> Bool
exiling s = Maybe.isJust (Scope.exiled s) || Foldable.any isExile (Scope.deeds s)

isExile :: Scope.Deed -> Bool
isExile = Foldable.elem (Text.pack "exiled") . Scope.participles

-- | The one card they exiled, in the slot holding it since. A token's or an
-- emblem's is what its creator exiled (CR 607.1d).
outcast :: Scope.Scope -> Maybe SlotName.SlotName
outcast s =
  Monad.guard (Set.disjoint (Set.fromList [Filter.IsToken, Filter.IsEmblem]) (Scope.bearer s)) *> case Scope.exiled s of
    Just (slot, several) -> Monad.guard (not several) *> Just slot
    Nothing -> fmap Scope.done (Foldable.find (\d -> isExile d && Scope.carded d) (Scope.deeds s))

-- | The scope once that card has been spoken of.
spoken :: Scope.Scope -> Scope.Scope
spoken s = maybe s (\slot -> Reference.reading slot s) (outcast s)

-- | The scope of a quoted ability, whose source is what the words around it said it
-- is an ability of.
within :: Scope.Scope -> Scope.Scope
within s =
  let kinds = Scope.bearer s
      attached subtype = Set.member (Filter.HasSubtype subtype) kinds
   in Scope.empty
        { Scope.amounts = Scope.amounts s,
          Scope.outcast = outcast s,
          Scope.noted = Scope.noted s,
          Scope.lax = Scope.lax s,
          Scope.forgone = Scope.forgone s,
          Scope.quoted = True,
          Scope.title = Scope.title s,
          Scope.cited = Scope.cited s,
          Scope.spellbook = Scope.spellbook s,
          Scope.permanent = True,
          Scope.kinds = kinds,
          Scope.host = (Monad.guard (attached (Subtype.Listed ListedSubtype.Equipment)) *> [Text.pack "equipped creature"]) <> (Monad.guard (attached (Subtype.Listed ListedSubtype.Aura)) *> [Text.pack "enchanted creature"]),
          Scope.granter = Monad.guard (Set.disjoint (Set.fromList [Filter.IsToken, Filter.IsEmblem]) kinds) *> Just Target.grantingSlot
        }

-- | What a quoted ability calls the object holding it: "this creature".
holder :: Scope.Scope -> Text.Text
holder s =
  let kinds = Scope.bearer s
      types = [CardType.Creature, CardType.Planeswalker, CardType.Land, CardType.Artifact, CardType.Enchantment]
      noun
        | Set.member Filter.IsToken kinds = Text.pack "token"
        | Set.member Filter.IsEmblem kinds = Text.pack "emblem"
        | otherwise = Maybe.maybe (Text.pack "permanent") (Oracle.Filter.cardType Oracle.Filter.Singular) (Foldable.find (\t -> Set.member (Filter.HasCardType t) kinds) types)
   in Text.pack "this " <> noun

-- | The text with a period or comma after a quotation moved inside it, as Oracle
-- text prints it.
punctuated :: Text.Text -> Text.Text
punctuated = Text.replace (Text.pack "'.\"") (Text.pack ".'\"") . Text.replace (Text.pack "\",") (Text.pack ",\"") . Text.replace (Text.pack "\".") (Text.pack ".\"")

-- | What a quotation may hold, with its period: a keyword (CR 702.1), or an
-- ability of a permanent (CR 113.3).
quotable :: Grammar Payload -> Grammar Payload -> Grammar [Modification]
quotable costed payload =
  let gaining :: (a -> Ability) -> (Ability -> Maybe a) -> Grammar a -> Grammar [Modification]
      gaining make match = Grammar.embed (pure . Modification.GainAbility . make) (\ms -> case ms of [Modification.GainAbility a] -> match a; _ -> Nothing)
      sentence g = Trigger.speaking (Grammar.after g ".")
      stating x =
        fmap (Modification.GainAbility . GrantedAbility.Static) (Static.changes x)
          <> (Monad.guard (Static.rules x /= mempty) *> [Modification.GainAbility (GrantedAbility.Rules (Static.rules x))])
      stated m = case m of
        Modification.GainAbility (GrantedAbility.Static x) -> Just mempty {Static.changes = [x]}
        Modification.GainAbility (GrantedAbility.Rules r) -> Just mempty {Static.rules = r}
        _ -> Nothing
   in Grammar.choice
        [ Grammar.embed (pure . Modification.GainKeyword) (\ms -> case ms of [Modification.GainKeyword k] -> Just k; _ -> Nothing) Syntax.Keyword.quoted,
          Grammar.partial (Just . fmap Modification.GainKeyword) (traverse (\m -> case m of Modification.GainKeyword k -> Just k; _ -> Nothing)) Syntax.Keyword.quotedTogether,
          gaining GrantedAbility.Triggered (\a -> case a of GrantedAbility.Triggered t -> Just t; _ -> Nothing) (triggered payload),
          gaining GrantedAbility.Activated (\a -> case a of GrantedAbility.Activated x -> Just x; _ -> Nothing) (activated costed),
          -- CR 702.177a, CR 702.142a.
          Grammar.choice (fmap (\(word, k) -> gaining (\x -> GrantedAbility.Activated x {ActivatedAbility.keyword = Just k}) (\a -> case a of GrantedAbility.Activated x | ActivatedAbility.keyword x == Just k -> Just x {ActivatedAbility.keyword = Nothing}; _ -> Nothing) (Grammar.before (word <> " \8212 ") (activated costed))) [("Exhaust", Keyword.Exhaust), ("Boast", Keyword.Boast)]),
          Grammar.embed stating (fmap mconcat . traverse stated) (sentence (Grammar.choice [Static.statics (quotation costed payload), Lending.statics (quotation costed payload)])),
          gaining (GrantedAbility.Static . Becoming.measuring) (\a -> case a of GrantedAbility.Static x -> Becoming.measured x; _ -> Nothing) (sentence Static.characteristic),
          gaining GrantedAbility.Replacement (\a -> case a of GrantedAbility.Replacement r -> Just r; _ -> Nothing) (sentence (Grammar.choice [Static.entering (quotation costed payload), Static.arrivals])),
          gaining GrantedAbility.Replacement (\a -> case a of GrantedAbility.Replacement r -> Just r; _ -> Nothing) (sentence (Grammar.choice [Grammar.partial Damage.alone (Just . pure) (Replacement.replacing Replacement.silent), Replacement.confined])),
          gaining GrantedAbility.SelfCostReduction (\a -> case a of GrantedAbility.SelfCostReduction r -> Just r; _ -> Nothing) (sentence (Grammar.choice [Pricing.flat, Pricing.own])),
          gaining GrantedAbility.SelfAlternativeCost (\a -> case a of GrantedAbility.SelfAlternativeCost c -> Just c; _ -> Nothing) (sentence Casting.alternative),
          gaining GrantedAbility.Player (\a -> case a of GrantedAbility.Player r -> Just r; _ -> Nothing) (sentence Static.governing),
          -- "You may play lands and cast permanent spells from your graveyard".
          Grammar.mentioning "you may " $
            Grammar.partial (Just . fmap (Modification.GainAbility . GrantedAbility.Player)) (Monad.mfilter (not . Foldable.null) . traverse (\m -> case m of Modification.GainAbility (GrantedAbility.Player r) -> Just r; _ -> Nothing)) (sentence Casting.rules)
        ]

-- | An activated ability (CR 602.1a) and the sentence restricting it, given how
-- what it does is read.
activated :: Grammar Payload -> Grammar (ActivatedAbility.ActivatedAbility Card.Card Ability)
activated payload =
  Grammar.partial (Just . fst) (\a -> Just (a, ())) (activatedBeside (Grammar.exactly "" ()) payload)

-- | 'activated', with a sentence between what it does and who may activate it
-- when.
activatedBeside :: Grammar a -> Grammar Payload -> Grammar (ActivatedAbility.ActivatedAbility Card.Card Ability, a)
activatedBeside beside payload =
  let make (((c, m), number), (x, (who, rs))) = ((costing c m) {ActivatedAbility.definedX = number, ActivatedAbility.activator = who, ActivatedAbility.restrictions = rs}, x)
      match (a, x) = (((ActivatedAbility.cost a, ActivatedAbility.modal a), ActivatedAbility.definedX a), (x, (ActivatedAbility.activator a, ActivatedAbility.restrictions a)))
      -- What X is where the ability says so after what it does (CR 107.3c).
      defined = Grammar.choice (Grammar.exactly "" Nothing : fmap (\words_ -> Grammar.exactly (" X is the mana value of " <> words_ <> ".") (Just DefinedX.MkDefinedX {DefinedX.quantity = Count.ofExiled, DefinedX.choice = Nothing})) ["the exiled card", "that card"])
      checked (a, x) = Monad.guard (fst (make (match (a, x))) == a) *> Just (match (a, x))
   in Grammar.partial (Just . make) checked (Grammar.both (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking (paidFor (Befalling.about [Target.selfSlot] Cost.cost))) ": ") payload) defined) (Grammar.both beside activating))

-- | Who may activate it (CR 602.2) and when.
activating :: Grammar (Activator.Activator, [ActivationRestriction.ActivationRestriction])
activating =
  let related = Activator.Related
      by relation = Grammar.partial (\rs -> Just (related relation, rs)) (\(who, rs) -> Monad.guard (who == related relation) *> Just rs)
      turn = TurnScope.PlayersTurn . PlayerRef.Relative
      step phase relation = ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase (PhaseSelector.Step (Phase.Beginning phase)) (turn relation))
      during = ActivationRestriction.DuringTurn (turn PlayerRelation.You)
      -- "Their" is of whoever activates it.
      times =
        Grammar.spelled
          [ (Text.pack "as a sorcery", [ActivationRestriction.SorcerySpeed]),
            (Text.pack "during their turn", [during]),
            (Text.pack "during their turn before the end step", [during, ActivationRestriction.BeforeStep (Phase.Ending EndingStep.EndStep)]),
            (Text.pack "during their draw step", [step BeginningStep.DrawStep PlayerRelation.You]),
            (Text.pack "during their upkeep", [step BeginningStep.Upkeep PlayerRelation.You]),
            (Text.pack "during any upkeep step", [step BeginningStep.Upkeep PlayerRelation.AnyPlayer])
          ]
      said opener only_ = Grammar.before opener (Grammar.choice [Grammar.exactly "." [], Grammar.before only_ (Grammar.after times ".")])
   in Grammar.choice
        [ by PlayerRelation.You restrictions,
          by PlayerRelation.AnyPlayer (said " Any player may activate this ability" " but only "),
          by PlayerRelation.Opponent (said " Only your opponents may activate this ability" " and only "),
          -- CR 508.1b.
          Grammar.exactly
            (" Only the player " <> Reference.self <> " is attacking may activate this ability and only during the declare attackers step.")
            (Activator.Player (PlayerRef.AttackedByBound Nothing Target.selfSlot), [ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase (PhaseSelector.Step (Phase.Combat CombatStep.DeclareAttackers)) (turn PlayerRelation.AnyPlayer))])
        ]

-- | An activated ability of that cost and no more words.
costing :: Cost.Type.Cost Keyword.Keyword -> Payload -> ActivatedAbility.ActivatedAbility Card.Card Ability
costing c m =
  ActivatedAbility.MkActivatedAbility
    { ActivatedAbility.cost = c,
      ActivatedAbility.costChoices = [],
      ActivatedAbility.maximumX = [],
      ActivatedAbility.definedX = Nothing,
      ActivatedAbility.modal = m,
      ActivatedAbility.restrictions = [],
      ActivatedAbility.activator = Activator.Related PlayerRelation.You,
      ActivatedAbility.condition = Nothing,
      ActivatedAbility.name = Monad.guard (Foldable.any (Foldable.any (Foldable.any losesItself . Clause.effects) . Mode.clauses) (Modal.modes m)) *> Just Becoming.losingItself,
      ActivatedAbility.keyword = Nothing,
      ActivatedAbility.copyability = Copyability.Copyable,
      ActivatedAbility.chosenPlayer = Nothing
    }

losesItself :: Effect.Effect Card.Card Ability -> Bool
losesItself e = case e of
  Effect.ModifyTarget m -> ModifyTarget.modification m == Modification.LoseNamedAbility Becoming.losingItself
  _ -> False

-- | An activation cost, any X in which is announced (CR 602.2b).
paidFor :: Grammar (Cost.Type.Cost Keyword.Keyword) -> Grammar (Cost.Type.Cost Keyword.Keyword)
paidFor =
  let varies c = Foldable.any (Foldable.elem ManaSymbol.Variable . ManaCost.unwrap) (Cost.Type.mana c) || Cost.announcing (Cost.Type.components c)
   in (. Reference.supposing (\s -> s {Scope.known = Scope.Announced, Scope.activating = True})) $
        Reference.noting
          ( \c s ->
              let granter = Cost.granterNamed (Cost.Type.components c)
               in (Cost.numbered_ (Cost.Type.components c) (Cost.removals (Cost.Type.components c) s))
                    { Scope.activating = False,
                      Scope.responding = False,
                      Scope.announced = varies c,
                      Scope.known = if varies c then Scope.Announced else Scope.Unknown,
                      Scope.victim = Cost.victims (Cost.Type.components c),
                      Scope.discarding = Cost.discards (Cost.Type.components c),
                      Scope.banishing = Cost.banishes (Cost.Type.components c),
                      -- A loyalty ability is no mana ability (CR 605.1a): its "or" is
                      -- chosen as it resolves.
                      Scope.modes = not (Foldable.any Cost.isLoyalty (Cost.Type.components c)),
                      Scope.granter = Monad.mplus granter (Scope.granter s),
                      Scope.antecedent = maybe (Scope.antecedent s) pure granter
                    }
          )

-- | "Activate only ..." (CR 602.5).
restrictions :: Grammar [ActivationRestriction.ActivationRestriction]
restrictions =
  let turn relation = ActivationRestriction.DuringTurn (TurnScope.PlayersTurn (PlayerRef.Relative relation))
      step phase relation = ActivationRestriction.DuringPhase (DuringPhase.MkDuringPhase (PhaseSelector.Step phase) (TurnScope.PlayersTurn (PlayerRef.Relative relation)))
      upkeep = Phase.Beginning BeginningStep.Upkeep
      before = ActivationRestriction.BeforeStep (Phase.Combat CombatStep.DeclareAttackers)
      -- CR 506.8g.
      sooner = ActivationRestriction.BeforeStep (Phase.Combat CombatStep.DeclareBlockers)
      times literal n = Grammar.exactly literal [ActivationRestriction.TimesEachTurn n]
      one =
        Grammar.choice
          [ Grammar.exactly "as a sorcery" [ActivationRestriction.SorcerySpeed],
            Grammar.exactly "as an instant" [ActivationRestriction.InstantSpeed],
            times "once each turn" 1,
            Grammar.exactly "once" [ActivationRestriction.TimesEver 1],
            Grammar.exactly "during your turn" [turn PlayerRelation.You],
            Grammar.exactly "during an opponent's turn" [turn PlayerRelation.Opponent],
            Grammar.exactly "during your upkeep" [step upkeep PlayerRelation.You],
            Grammar.exactly "during your turn, before attackers are declared" [turn PlayerRelation.You, before],
            Grammar.exactly "before attackers are declared" [before],
            Grammar.exactly "before blockers are declared" [sooner],
            Grammar.exactly "during the declare attackers step" [step (Phase.Combat CombatStep.DeclareAttackers) PlayerRelation.AnyPlayer],
            Grammar.exactly "during the declare blockers step" [step (Phase.Combat CombatStep.DeclareBlockers) PlayerRelation.AnyPlayer],
            Grammar.embed (pure . ActivationRestriction.OnlyIf) (\rs -> case rs of [ActivationRestriction.OnlyIf c] -> Just c; _ -> Nothing) (Grammar.before "if " (Reference.sourceAlone (Grammar.choice [Condition.condition, Reference.laxly Condition.bare])))
          ]
   in Grammar.choice
        [ Grammar.exactly "" [],
          Grammar.before " Activate only " (Grammar.after (Grammar.chunked (Grammar.word " and only ") one) "."),
          -- CR 113.6b.
          Grammar.exactly (" You may also activate this ability while " <> Reference.self <> " is in your graveyard.") [ActivationRestriction.OnlyIf Condition.abroad],
          times " Activate no more than twice each turn." 2,
          times " Activate no more than three times each turn." 3
        ]

-- | A triggered ability (CR 603.1), likewise.
triggered :: Grammar Payload -> Grammar (TriggeredAbility.TriggeredAbility Card.Card Ability)
triggered payload =
  let make ((((c, gate), zones), said), limit) = let m = parted limit said in (triggering c m) {TriggeredAbility.intervening = gate, TriggeredAbility.functionsFrom = Set.union zones (homes gate m), TriggeredAbility.limit = limit}
      match t = Just ((((TriggeredAbility.condition t, TriggeredAbility.intervening t), Set.difference (TriggeredAbility.functionsFrom t) (homes (TriggeredAbility.intervening t) (TriggeredAbility.modal t))), joined (TriggeredAbility.limit t) (TriggeredAbility.modal t)), TriggeredAbility.limit t)
      -- "Do this" is to cast the spell, not what becomes of it, which is done though
      -- none was cast: the offer is a clause of its own.
      parted limit m = case (limit, single m) of
        (TriggerLimit.PerTurn (SpentOn.TakingInstruction _), Just (x, [c])) | o : rest@(_ : _) <- Foldable.toList (Clause.effects c), offers o, plainly c -> clausal m x [c {Clause.effects = Seq.singleton o}, c {Clause.effects = Seq.fromList rest}]
        _ -> m
      joined limit m = case (limit, single m) of
        (TriggerLimit.PerTurn (SpentOn.TakingInstruction _), Just (x, [c, d])) | [o] <- Foldable.toList (Clause.effects c), offers o, plainly c, plainly d -> clausal m x [c {Clause.effects = Clause.effects c <> Clause.effects d}]
        _ -> m
      single m = case Foldable.toList (Modal.modes m) of
        [x] -> Just (x, Foldable.toList (Mode.clauses x))
        _ -> Nothing
      clausal m x cs = m {Modal.modes = Seq.singleton x {Mode.clauses = Seq.fromList cs}}
      plainly c = Clause.optionality c == Optionality.Mandatory && Maybe.isNothing (Clause.payGate c) && Maybe.isNothing (Clause.condition c) && Maybe.isNothing (Clause.ifTaken c)
      offers e = case e of
        Effect.OfferCast o -> OfferCast.optionality o == CastObligation.Optional
        _ -> False
      -- Where a condition (CR 113.6b), or an offer to cast it (CR 113.6m), has the
      -- source be.
      homes gate m = Set.union (Foldable.fold (gate >>= whence)) (if Foldable.any (Foldable.any (Foldable.any offersSource . Clause.effects) . Mode.clauses) (Modal.modes m) then Set.singleton Zone.Graveyard else Set.empty)
      offersSource e = case e of
        Effect.OfferCast o -> OfferCast.ref o == Just (ObjectRef.InSlot Target.selfSlot)
        _ -> False
      whence gate = Monad.mfilter (not . Set.null) (Just (Condition.haunts gate))
      limited = Grammar.choice [Grammar.exactly "" TriggerLimit.Unlimited, Grammar.exactly " This ability triggers only once each turn." (TriggerLimit.PerTurn (SpentOn.Triggering 1)), Grammar.exactly " This ability triggers only once." TriggerLimit.OncePerGame, Grammar.exactly " Do this only once each turn." (TriggerLimit.PerTurn (SpentOn.TakingInstruction (ClauseIndex.MkClauseIndex 0)))]
      -- An X in the source's mana cost is no triggered ability's.
      unannounced = Reference.noting (\_ s -> s {Scope.announced = False, Scope.responding = True}) (Trigger.header intervening)
      -- "If [condition]" after the event (CR 603.4).
      intervening = Grammar.choice [Grammar.exactly "" Nothing, Grammar.embed Just id (Grammar.before "if " (Grammar.after (Comparing.parting . Grammar.choice $ [Condition.resolving, Condition.ofNamed, Condition.astray, Melding.paired, Grammar.exactly (Reference.self <> " is in your graveyard") Condition.buried, Reference.noting (\_ s -> s {Scope.antecedent = [Target.selfSlot], Scope.plural = False}) (Grammar.exactly (Reference.self <> " is in your graveyard or on the battlefield") Condition.abroad)]) ", "))]
      -- Not of the first instruction, whose "if" a trigger's own words end with.
      ungated t = Maybe.isJust (TriggeredAbility.intervening t) || not (Foldable.any (Foldable.any Melding.pairs . Clause.condition) (Foldable.concatMap (take 1 . Foldable.toList . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))))
      -- "Do this" is of the first instruction, which may be declined (CR 603.2h).
      declinable t = case TriggeredAbility.limit t of
        TriggerLimit.PerTurn (SpentOn.TakingInstruction _) -> Foldable.all (Foldable.any (\c -> Clause.optionality c /= Optionality.Mandatory || Maybe.isJust (Clause.payGate c) || Foldable.any offers (sole c)) . take 1 . Foldable.toList . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))
        _ -> True
      sole c = case Foldable.toList (Clause.effects c) of
        [e] -> Just e
        _ -> Nothing
      whole = Grammar.admitting (\_ t -> ungated t && declinable t) (Grammar.embed make match (Grammar.both (Grammar.both (Trigger.speaking unannounced) payload) limited))
      beside = Reference.laxly (Grammar.partial (\((c, m), limit) -> Just ((triggering c m) {TriggeredAbility.intervening = Just Condition.yourTurn, TriggeredAbility.limit = limit})) (const Nothing) (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking (Reference.noting (\_ s -> s {Scope.announced = False, Scope.responding = True}) Trigger.condition)) " during your turn, ") payload) limited))
      theirs =
        Grammar.partial
          (\((c, m), limit) -> fmap (\d -> (triggering d m) {TriggeredAbility.limit = limit}) (Trigger.within PlayerRelation.Opponent c))
          ( \t -> do
              c <- Trigger.without PlayerRelation.Opponent (TriggeredAbility.condition t)
              Monad.guard (Maybe.isNothing (TriggeredAbility.intervening t)) *> Just ((c, TriggeredAbility.modal t), TriggeredAbility.limit t)
          )
          (Grammar.both (Grammar.both (Grammar.after (Trigger.speaking (Reference.noting (\_ s -> s {Scope.announced = False, Scope.responding = True}) Trigger.condition)) " during an opponent's turn, ") payload) limited)
      -- "While you're the monarch", said of the event.
      whilst =
        Grammar.embed
          (\(((c, gate), m), limit) -> (triggering c m) {TriggeredAbility.intervening = gate, TriggeredAbility.checked = if Maybe.isJust gate then InterveningCheck.OnTriggerOnly else InterveningCheck.OnTriggerAndResolution, TriggeredAbility.limit = limit})
          (\t -> Just (((TriggeredAbility.condition t, TriggeredAbility.intervening t), TriggeredAbility.modal t), TriggeredAbility.limit t))
          (Grammar.both (Grammar.both (Trigger.speaking (resolving_ Trigger.whilst)) payload) limited)
      interred =
        Grammar.embed
          (\((c, m), limit) -> (triggering c m) {TriggeredAbility.functionsFrom = Set.singleton Zone.Graveyard, TriggeredAbility.limit = limit})
          (\t -> Just ((TriggeredAbility.condition t, TriggeredAbility.modal t), TriggeredAbility.limit t))
          (Grammar.both (Grammar.both (Trigger.speaking (resolving_ Trigger.interred)) payload) limited)
      -- The game's first, whoever's turn it is in, of what is there as the game
      -- begins (CR 315.2).
      earliest =
        let begins = TriggerCondition.StepBegins StepBegins.MkStepBegins {StepBegins.phase = Phase.Beginning BeginningStep.Upkeep, StepBegins.ordinal = Nothing, StepBegins.scope = TurnScope.PlayersTurn (PlayerRef.Relative PlayerRelation.AnyPlayer)}
         in Grammar.embed (\m -> (triggering begins m) {TriggeredAbility.limit = TriggerLimit.OncePerGame}) (Just . TriggeredAbility.modal) (Grammar.admitting (\s _ -> Set.member (Filter.HasCardType CardType.Conspiracy) (Scope.kinds s)) . Grammar.before "At the beginning of the first upkeep, " $ Trigger.speaking (resolving_ payload))
      resolving_ :: Grammar a -> Grammar a
      resolving_ = Reference.noting (\_ s -> s {Scope.announced = False, Scope.responding = True})
      -- "This ability also triggers if ~ is in exile", for one of a permanent (CR
      -- 113.6b).
      ranging =
        Grammar.partial
          (\(t, zone) -> Monad.guard (Set.null (TriggeredAbility.functionsFrom t)) *> Just t {TriggeredAbility.functionsFrom = Set.fromList [Zone.Battlefield, zone]})
          (\t -> case Set.toList (Set.delete Zone.Battlefield (TriggeredAbility.functionsFrom t)) of [zone] | Set.member Zone.Battlefield (TriggeredAbility.functionsFrom t) -> Just (t {TriggeredAbility.functionsFrom = Set.empty}, zone); _ -> Nothing)
          (Grammar.both whole (Grammar.before (" This ability also triggers if " <> Reference.self <> " is in ") (Grammar.choice [Grammar.exactly "exile." Zone.Exile, Grammar.exactly "your graveyard." Zone.Graveyard])))
      -- Two such abilities on one object are lost apart, so each is named for its
      -- event (CR 113.10b).
      forfeiting =
        Grammar.partial
          (\t -> Monad.guard (loses Becoming.losingItself t) *> Just (renaming Becoming.losingItself (title t) t) {TriggeredAbility.name = Just (title t)})
          (\t -> Monad.guard (TriggeredAbility.name t == Just (title t) && loses (title t) t) *> Just (renaming (title t) Becoming.losingItself t) {TriggeredAbility.name = Nothing})
          whole
      title t = AbilityName.MkAbilityName . Text.pack $ case TriggeredAbility.condition t of
        TriggerCondition.SpellCast _ -> "castTrigger"
        _ -> "trigger"
      loses name t = Foldable.any (Foldable.any (Foldable.any (\e -> case e of Effect.ModifyTarget m -> ModifyTarget.modification m == Modification.LoseNamedAbility name; _ -> False) . Clause.effects) . Mode.clauses) (Modal.modes (TriggeredAbility.modal t))
      renaming from to t =
        let renamed e = case e of
              Effect.ModifyTarget x | ModifyTarget.modification x == Modification.LoseNamedAbility from -> Effect.ModifyTarget x {ModifyTarget.modification = Modification.LoseNamedAbility to}
              _ -> e
            m = TriggeredAbility.modal t
         in t {TriggeredAbility.modal = m {Modal.modes = fmap (\x -> x {Mode.clauses = fmap (\c -> c {Clause.effects = fmap renamed (Clause.effects c)}) (Mode.clauses x)}) (Modal.modes m)}}
   in Grammar.choice [Grammar.admitting (\_ t -> not (loses Becoming.losingItself t)) whole, Grammar.mentioning " this ability" forfeiting, earliest, Grammar.mentioning " This ability also triggers if " ranging, whilst, Grammar.mentioning (" while " <> Reference.self <> " is in your graveyard, ") (Reference.wanting interred), Grammar.mentioning " during your turn, " beside, Grammar.mentioning " during an opponent's turn, " theirs]

-- | A triggered ability on that event and no more words.
triggering :: TriggerCondition.TriggerCondition -> Payload -> TriggeredAbility.TriggeredAbility Card.Card Ability
triggering c m =
  TriggeredAbility.MkTriggeredAbility
    { TriggeredAbility.condition = c,
      TriggeredAbility.modal = m,
      TriggeredAbility.intervening = Nothing,
      TriggeredAbility.checked = InterveningCheck.OnTriggerAndResolution,
      TriggeredAbility.name = Nothing,
      TriggeredAbility.limit = TriggerLimit.Unlimited,
      TriggeredAbility.functionsFrom = Set.empty,
      TriggeredAbility.keyword = Nothing,
      TriggeredAbility.fixed = []
    }
